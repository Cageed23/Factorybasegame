class_name Blocks
## Block types: names, hardness, drops and the generated texture atlas.

const AIR := 0
const STONE := 1
const DIRT := 2
const IRON_ORE := 3
const COAL := 4
const FOUNDATION := 5
const BEDROCK := 6

const ATLAS_TILES := 4
const TILE_PIXELS := 16

## seconds = time to dig one block, drop = item that lands in the inventory.
const DATA := {
	STONE: {"name": "Gestein", "seconds": 0.45, "drop": "stone", "color": Color(0.40, 0.39, 0.40)},
	DIRT: {"name": "Verseuchte Erde", "seconds": 0.25, "drop": "", "color": Color(0.36, 0.29, 0.18)},
	IRON_ORE: {"name": "Eisenerz", "seconds": 0.8, "drop": "iron", "color": Color(0.72, 0.42, 0.27)},
	COAL: {"name": "Kohle", "seconds": 0.6, "drop": "coal", "color": Color(0.10, 0.10, 0.12)},
	FOUNDATION: {"name": "Foundation", "seconds": 0.5, "drop": "stone", "color": Color(0.50, 0.53, 0.55)},
	BEDROCK: {"name": "Grundgestein", "seconds": -1.0, "drop": "", "color": Color(0.14, 0.13, 0.16)},
}


static func is_diggable(id: int) -> bool:
	return DATA.has(id) and DATA[id].seconds > 0.0


static func create_library() -> VoxelBlockyLibrary:
	var material := StandardMaterial3D.new()
	material.albedo_texture = _create_atlas()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95

	var library := VoxelBlockyLibrary.new()
	library.add_model(VoxelBlockyModelEmpty.new())
	for id: int in range(1, DATA.size() + 1):
		var model := VoxelBlockyModelCube.new()
		model.atlas_size_in_tiles = Vector2i(ATLAS_TILES, ATLAS_TILES)
		for side in VoxelBlockyModel.SIDE_COUNT:
			model.set_tile(side, Vector2i(id % ATLAS_TILES, id / ATLAS_TILES))
		model.set_material_override(0, material)
		library.add_model(model)
	library.bake()
	return library


static func _create_atlas() -> ImageTexture:
	var size := ATLAS_TILES * TILE_PIXELS
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for id: int in DATA:
		var origin := Vector2i(id % ATLAS_TILES, id / ATLAS_TILES) * TILE_PIXELS
		for y in TILE_PIXELS:
			for x in TILE_PIXELS:
				image.set_pixelv(origin + Vector2i(x, y), _pixel(id, x, y, rng))
	return ImageTexture.create_from_image(image)


static func _pixel(id: int, x: int, y: int, rng: RandomNumberGenerator) -> Color:
	var base: Color = DATA[id].color
	var shade := rng.randf_range(-0.05, 0.05)
	match id:
		IRON_ORE, COAL:
			# Ore spots inside ordinary rock.
			var spot := sin(x * 1.1 + id) * cos(y * 0.9 + id * 2.0)
			if spot < 0.25:
				base = DATA[STONE].color
		FOUNDATION:
			if x == 0 or y == 0 or x == 15 or y == 15:
				return base.darkened(0.45)
			if x in [2, 13] and y in [2, 13]:
				return base.lightened(0.35)
			shade *= 0.4
	return Color(base.r + shade, base.g + shade, base.b + shade)
