shader_type spatial;
// Rock without seams: textures are projected from three sides (triplanar).
// Which material shows where follows the same rules as Ground.material_at().

uniform sampler2D rock : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler3D iron_veins : repeat_enable, filter_linear;
uniform sampler3D coal_veins : repeat_enable, filter_linear;
uniform float iron_threshold;
uniform float coal_threshold;
uniform float vein_size = 64.0;
uniform sampler3D hard_veins : repeat_enable, filter_linear;
uniform float hard_threshold;
uniform sampler2D surface_map : repeat_disable, filter_linear;
uniform float map_size;
uniform vec3 hard_color : source_color;
uniform vec3 moss_color : source_color = vec3(0.19, 0.23, 0.10);
uniform vec3 stone_color : source_color;
uniform vec3 dirt_color : source_color;
uniform vec3 iron_color : source_color;
uniform vec3 coal_color : source_color;
uniform vec3 concrete_color : source_color;

varying vec3 world_position;
varying vec3 world_normal;
// How much of the surface is sprayed concrete. The terrain paints it as texture 1.
varying float concrete;

vec4 unpack_bytes(float packed) {
	uint bits = floatBitsToUint(packed);
	return vec4(uvec4(bits, bits >> 8u, bits >> 16u, bits >> 24u) & uvec4(255u));
}

void vertex() {
	vec4 indices = unpack_bytes(CUSTOM1.x);
	vec4 weights = unpack_bytes(CUSTOM1.y);
	concrete = dot(weights, vec4(equal(indices, vec4(1.0)))) / max(dot(weights, vec4(1.0)), 1.0);
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float triplanar(sampler2D image, vec3 point, vec3 weight) {
	return texture(image, point.zy).r * weight.x
			+ texture(image, point.xz).r * weight.y
			+ texture(image, point.xy).r * weight.z;
}

void fragment() {
	vec3 normal = normalize(world_normal);
	vec3 weight = pow(abs(normal), vec3(6.0));
	weight /= weight.x + weight.y + weight.z;

	float large = triplanar(rock, world_position * 0.07, weight);
	float small = triplanar(rock, world_position * 0.31, weight);
	float shade = mix(0.35, 1.25, clamp(large * 0.45 + small * 0.7, 0.0, 1.0));

	float grain = (small - 0.5) * 0.04;
	float iron = smoothstep(-0.012, 0.012, texture(iron_veins, world_position / vein_size).r - iron_threshold + grain);
	float coal = smoothstep(-0.012, 0.012, texture(coal_veins, world_position / vein_size).r - coal_threshold + grain);
	float hard = smoothstep(-0.008, 0.008, texture(hard_veins, world_position / vein_size).r - hard_threshold + grain * 0.5);
	// Red is the height of the surface, green the thickness of the soil.
	vec2 surface = texture(surface_map, world_position.xz / map_size + 0.5).rg;
	float below = surface.r - world_position.y;
	float dirt = smoothstep(-0.4, 0.4, surface.g - below + (large - 0.5))
			* smoothstep(0.0, 0.8, surface.g);
	float moss = smoothstep(0.7, 0.3, below) * smoothstep(0.35, 0.6, normal.y + (large - 0.5) * 0.5);
	iron *= 1.0 - hard;
	coal *= 1.0 - hard;
	coal *= 1.0 - iron;
	iron *= 1.0 - dirt;
	coal *= 1.0 - dirt;

	hard *= 1.0 - dirt;
	vec3 color = mix(stone_color, hard_color, hard);
	color = mix(color, mix(dirt_color, moss_color, moss * (0.45 + large * 0.6)), dirt);
	color = mix(color, coal_color, coal);
	color = mix(color, iron_color, iron);
	// A little moss on the ledges of the cliffs.
	color = mix(color, moss_color, (1.0 - dirt) * moss * large);
	// Rock that has always been in the open is dark and weathered, ore shines through only faintly.
	float weathered = (1.0 - dirt) * smoothstep(5.5, 3.5, below);
	color = mix(color, mix(stone_color, color, 0.45) * vec3(0.50, 0.53, 0.50), weathered);
	float sprayed = smoothstep(0.35, 0.65, concrete + (small - 0.5) * 0.3);
	color = mix(color, concrete_color, sprayed);
	shade = mix(shade, 0.8 + small * 0.35, sprayed);
	hard *= 1.0 - weathered;
	iron *= (1.0 - sprayed) * (1.0 - weathered);
	coal *= 1.0 - sprayed;
	hard *= 1.0 - sprayed;
	ALBEDO = color * shade;
	ROUGHNESS = mix(0.95, 0.45, max(max(iron, coal), hard * 0.8));
	METALLIC = iron * 0.3;

	vec3 bump_x = texture(rock_normal, world_position.zy * 0.31).xyz * 2.0 - 1.0;
	vec3 bump_y = texture(rock_normal, world_position.xz * 0.31).xyz * 2.0 - 1.0;
	vec3 bump_z = texture(rock_normal, world_position.xy * 0.31).xyz * 2.0 - 1.0;
	vec3 bump = vec3(0.0, bump_x.y, bump_x.x) * weight.x
			+ vec3(bump_y.x, 0.0, bump_y.y) * weight.y
			+ vec3(bump_z.x, bump_z.y, 0.0) * weight.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normal + bump * mix(0.9, 0.35, sprayed)), 0.0)).xyz);
}
