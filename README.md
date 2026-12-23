# Bunker-Fabrik (Arbeitstitel)

Ein Überlebensspiel in der Ego-Perspektive: Du startest in einem Safehouse im Wald. Die Luft
ist giftig, also gräbst du dir unter der Erde einen Bunker und baust ihn zur Fabrik aus.

**Stand:** Technik-Prototyp mit glattem, frei grabbarem Gestein. Graben, Bauen, Strom
und Luft funktionieren. Wasser, Förderbänder und Speichern gibt es noch nicht.
Alle Grafiken sind Platzhalter.

## Projekt öffnen

1. [Godot 4.7.1](https://godotengine.org/download) herunterladen (normale Version, nicht .NET).
2. In Godot **Importieren** wählen und die Datei `project.godot` öffnen.
3. Mit **F5** starten.

## Steuerung

| Taste | Aktion |
| --- | --- |
| WASD, Leertaste | laufen, springen |
| Linksklick | Werkzeug benutzen (zum Abbauen gedrückt halten) |
| 1–8 oder Mausrad | Werkzeug wählen |
| X | Gebautes abbauen, Material kommt zurück |
| E | Tür öffnen, Generator mit Kohle befüllen |
| R | Richtung für das nächste Rohr wechseln, nach dem Tod neu anfangen |
| F1 | Cheat-Modus zum Testen an und aus |
| Esc | Maus freigeben |

Foundations brauchen einen ausgehobenen Raum von etwa zwei Metern Höhe. Maschinen brauchen
2×2 Foundations und zwei Meter freie Höhe.

Foundations liegen immer am Fadenkreuz. Ist die Stelle belegt, rutschen sie an den
nächsten freien Platz.

**Cheat-Modus (F1):** Du fliegst durch Gestein, bist unverwundbar, gräbst schneller und
baust kostenlos. Leertaste steigt, Umschalt sinkt, F2 bringt dich an die Oberfläche,
F3 zurück ins Safehouse.

## Überleben

- Draußen vergiftest du dich langsam. Das Safehouse schützt dich nur einige Minuten, und jede
  offene Tür lässt Gift herein.
- Durch die **Luke** im Boden gräbst du dich nach unten. Stelle **Leitern** an die Wand, sonst
  kommst du nicht mehr hoch. Holz bekommst du von Bäumen.
- **Urgestein** lässt sich nicht abbauen. Plane deinen Bunker darum herum.
- Jede Höhle hat eine begrenzte Menge Sauerstoff. Du verbrauchst ihn, und Graben verdünnt ihn.
  Erst wenn er ganz leer ist, erstickst du.
- Die **Luftturbine** holt Luft von der Oberfläche. Dafür brauchst du **Rohre** von ihrem Stutzen
  bis nach draußen. Rohre gehen in alle Richtungen, Kurven entstehen von selbst.
  Die Luft enthält aber auch Gift.
- Der **Luftfilter** entfernt das Gift.
- Der **Generator** versorgt beide mit Strom, solange er Kohle hat. Reicht der Strom nicht,
  stehen die zuletzt gebauten Maschinen still.
- Gräbst du bis zur Oberfläche, strömt Gift ein. Mit **Spritzbeton** dichtest du Lecks ab
  und trennst Höhlen voneinander.

## Wo steht was?

| Datei | Inhalt |
| --- | --- |
| `scripts/ground.gd` | Gestein und Erze: Farbe, Abbauzeit, Häufigkeit |
| `shaders/rock.gdshader` | Aussehen des Gesteins |
| `scripts/world_generator.gd` | Form der Landschaft |
| `scripts/house.gd` | Safehouse mit Tür |
| `scripts/forest.gd` | Bäume |
| `scripts/pipe.gd`, `scripts/ladder.gd` | Rohre und Leitern |
| `scripts/world.gd` | Bauregeln: Was darf wo abgebaut oder gebaut werden? |
| `scripts/air.gd` | Sauerstoff, Gift und Lecks in den Höhlen |
| `scripts/foundation.gd` | Bodenplatten |
| `scripts/machine.gd` | Maschinen: Kosten, Strom, Wirkung und Aussehen |
| `scripts/player.gd` | Laufen, Atmen, Abbauen, Bauen |
| `scripts/hud.gd` | Anzeige auf dem Bildschirm |

## Erste Schritte zum Mitprogrammieren

Immer nur eine Sache ändern, speichern und mit F5 ausprobieren.

1. **Schneller graben:** In `ground.gd` bei `STONE` den Wert `seconds` von `1.3` auf `0.5` setzen.
2. **Mehr Eisen:** In `ground.gd` den Wert `IRON_SHARE` von `0.10` auf `0.25` setzen.
   Das heißt, ein Viertel des Gesteins ist Eisenerz.
3. **Größere Bissen:** In `world.gd` den Wert `DIG_RADIUS` von `1.0` auf `1.6` setzen.
   Jeder Schlag gräbt dann ein größeres Loch.
4. **Weniger Urgestein:** In `ground.gd` den Wert `HARD_SHARE` von `0.22` auf `0.1` setzen.
5. **Mehr Zeit zum Atmen:** In `player.gd` den Wert `BREATHING` von `0.3` auf `0.15` setzen.
   Du verbrauchst dann nur halb so viel Sauerstoff.

## Tests

```
godot --headless --path . --script res://tests/test_building.gd
godot --headless --path . --script res://tests/test_air.gd
godot --headless --path . --script res://tests/test_world.gd
```

## Verwendete Software

[Voxel Tools for Godot](https://github.com/Zylann/godot_voxel) 1.7 von Marc Gilleron,
Lizenz in `addons/zylann.voxel/LICENSE.md`. Enthalten sind nur die Dateien für Windows und Linux (64 Bit).
