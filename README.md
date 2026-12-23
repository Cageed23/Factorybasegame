# Bunker-Fabrik (Arbeitstitel)

Ein Überlebensspiel im Voxel-Stil: Die Oberfläche ist giftig, also gräbst du dir
unter der Erde einen Bunker und baust ihn zur Fabrik aus.

**Stand:** Technik-Prototyp. Graben, Foundations und Maschinen funktionieren.
Luft, Wasser, Förderbänder und Speichern gibt es noch nicht.

## Projekt öffnen

1. [Godot 4.7.1](https://godotengine.org/download) herunterladen (normale Version, nicht .NET).
2. In Godot **Importieren** wählen und die Datei `project.godot` öffnen.
3. Mit **F5** starten.

## Steuerung

| Taste | Aktion |
| --- | --- |
| WASD, Leertaste | laufen, springen |
| Linksklick | Werkzeug benutzen (zum Abbauen gedrückt halten) |
| 1–5 oder Mausrad | Werkzeug wählen |
| X | Maschine abbauen, Material kommt zurück |
| Esc | Maus freigeben |

Maschinen brauchen 2×2 Foundations und zwei Blöcke freie Höhe.

## Wo steht was?

| Datei | Inhalt |
| --- | --- |
| `scripts/blocks.gd` | Blockarten: Farbe, Abbauzeit, was sie fallen lassen |
| `scripts/world_generator.gd` | Welt: Oberfläche, Erzadern, Startraum |
| `scripts/world.gd` | Bauregeln: Was darf wo abgebaut oder gebaut werden? |
| `scripts/machine.gd` | Maschinen: Kosten und Aussehen |
| `scripts/player.gd` | Laufen, Zielen, Abbauen, Bauen |
| `scripts/hud.gd` | Anzeige auf dem Bildschirm |

## Erste Schritte zum Mitprogrammieren

Immer nur eine Sache ändern, speichern und mit F5 ausprobieren.

1. **Schneller graben:** In `blocks.gd` bei `STONE` den Wert `seconds` von `0.45` auf `0.2` setzen.
2. **Mehr Eisen:** In `world_generator.gd` bei `_iron` die Zahl `0.42` auf `0.3` senken.
   Der Zufallswert muss über dieser Schwelle liegen, also gibt eine kleinere Zahl mehr Erz.
3. **Größerer Startraum:** In `world_generator.gd` bei `START_ROOM` die zweite Zahlengruppe
   ändern. Sie bedeutet Breite, Höhe und Länge.

## Tests

```
godot --headless --path . --script res://tests/test_building.gd
```

## Verwendete Software

[Voxel Tools for Godot](https://github.com/Zylann/godot_voxel) 1.7 von Marc Gilleron,
Lizenz in `addons/zylann.voxel/LICENSE.md`. Enthalten sind nur die Dateien für Windows und Linux (64 Bit).
