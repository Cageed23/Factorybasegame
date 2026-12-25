# Bunker-Fabrik (Arbeitstitel)

Ein Überlebensspiel in der Ego-Perspektive: Du startest in einem Safehouse in einem Waldtal,
umgeben von hohen Felsen. Nach 10 Minuten strömt Gift über die Felskante ins Tal. Bis dahin
gräbst du dir unter der Erde einen Bunker und baust ihn zur Fabrik aus.

**Stand:** Technik-Prototyp mit glattem, frei grabbarem Gestein. Graben, Bauen, Strom,
Luft, Inventar, Förderbänder, Ausflüge und Pflanzen funktionieren. Wasser, Ton und Speichern gibt es noch nicht.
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
| 1–9, 0 oder Mausrad | Platz in der Leiste wählen |
| Tab | Inventar öffnen, Bauteile und Maschinen herstellen |
| V | nächstes Eisenerz und nächste Kohle anzeigen |
| X | Gebautes abbauen, es kommt samt Inhalt ins Inventar |
| E | Tür öffnen, Maschine leeren und auffüllen, Pflanzen ernten |
| F | Kartoffel essen |
| L | Taschenlampe an und aus |
| G | Gasmaske auf- und absetzen |
| Q | Stimpack benutzen |
| R | Rohr, Förderband oder Maschine drehen, nach dem Tod neu anfangen |
| H | Hilfe ein- und ausblenden |
| F1 | Cheat-Modus zum Testen an und aus |
| Esc | Maus freigeben |

Foundations brauchen einen ausgehobenen Raum von etwa zwei Metern Höhe. Maschinen brauchen
2×2 Foundations und zwei Meter freie Höhe.

Foundations liegen immer am Fadenkreuz. Ist die Stelle belegt, rutschen sie an den
nächsten freien Platz.

**Cheat-Modus (F1):** Du fliegst durch Gestein, bist unverwundbar, gräbst schneller und
baust kostenlos. Leertaste steigt, Umschalt sinkt, F2 bringt dich an die Oberfläche,
F3 zurück ins Safehouse. F4 spult das Gift vor: erst bis zur Ankunft, dann bis das Tal voll ist.

## Inventar und Fabrik

- **Tab** zeigt links, was du bei dir hast, und rechts, was du herstellen kannst. Zeig auf ein
  Bauteil oder eine Maschine und drück eine Zahl, dann liegt es auf diesem Platz der Leiste.
- Maschinen stellst du im Inventar her und nimmst sie dann in die Hand. Leitern, Foundations,
  Rohre und Förderbänder entstehen beim Bauen von selbst, wenn das Material reicht.
- Der **Schmelzofen** macht aus Eisenerz und Kohle Eisenbarren. Er braucht keinen Strom.
- Der **Erzbohrer** fördert ohne Ende, was unter ihm liegt. Die Vorschau zeigt vorher, was das ist.
- **Förderbänder** laufen in deine Blickrichtung. Maschinen geben Fertiges an ihrer orangen
  Kante aus und nehmen von allen Seiten an.
- Das **Lager** nimmt alles an und gibt es an seiner orangen Kante wieder auf ein Band.

## Überleben

- Oben läuft die Uhr, bis das Gift kommt. Danach kriecht es vier Minuten lang von den Felsen zum Safehouse.
- Danach vergiftest du dich draußen langsam. Das Safehouse schützt dich nur einige Minuten, und jede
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

## Ausflüge und Garten

- Im Tal wachsen **Wildkartoffeln** (weiße Blüten). Sie geben Kartoffeln und **Samen**.
- Wo das Gift ist, wachsen weiter draußen leuchtende **Giftblüten**. Daraus werden **Stimpacks**
  und der **Giftbrenner**, der Gift aus dem Raum saugt und Strom daraus macht.
- Die **Gasmaske** hält das Gift ab, solange sie eine **Filterpatrone** hat. Eine reicht 75 Sekunden.
  Ohne Maske überlebst du draußen nur etwa 50 Sekunden.
- Ein Samen bepflanzt einen **Pflanztrog** für immer. Mit zwei Lampen in der Nähe gibt er alle
  4 Minuten zwei Kartoffeln und erzeugt Sauerstoff. Zwei Tröge ersetzen, was du atmest.
- Ein voller Magen reicht 15 Minuten.

## Grubenlampen

Lampen hängst du an Fels, Boden oder Hauswände. Ihr Licht zeigt, wie es dem Raum geht:

| Licht | Bedeutung |
| --- | --- |
| warm | Strom und Luft sind gut |
| flackert | Strom reicht nicht, oder ein Generator hat für weniger als eine Minute Kohle |
| aus | kein Strom, es ist stockdunkel |
| grün | Gift in der Luft |
| blau | wenig Sauerstoff |

Unter Tage gibt es kein anderes Licht. Fällt der Strom aus, siehst du fast nichts mehr. Dann hilft
die **Taschenlampe** (L). Eine Batterie reicht 4 Minuten. Du startest mit einer vollen und einer als
Ersatz, weitere liegen in orangen **Rucksäcken** oben im Tal. Auch ein brennender Schmelzofen
leuchtet, er braucht keinen Strom.

## Wo steht was?

| Datei | Inhalt |
| --- | --- |
| `scripts/ground.gd` | Gestein und Erze: Farbe, Abbauzeit, Häufigkeit |
| `shaders/rock.gdshader` | Aussehen des Gesteins |
| `scripts/world_generator.gd` | Form der Landschaft |
| `scripts/house.gd` | Safehouse mit Tür |
| `scripts/forest.gd` | Bäume |
| `scripts/poison_cloud.gd` | Wann und wie schnell das Gift ins Tal strömt |
| `scripts/items.gd` | Alle Gegenstände: Name, Kosten, Beschreibung |
| `scripts/inventory_screen.gd` | Inventar und Herstellen |
| `scripts/belt.gd` | Förderbänder |
| `scripts/lamp.gd` | Grubenlampen und ihre Farben |
| `scripts/wild_plant.gd` | Wildkartoffeln, Giftblüten und Rucksäcke im Tal |
| `scripts/goals.gd` | Die Ziele am Anfang |
| `scripts/pipe.gd`, `scripts/ladder.gd` | Rohre und Leitern |
| `scripts/world.gd` | Bauregeln: Was darf wo abgebaut oder gebaut werden? |
| `scripts/air.gd` | Sauerstoff, Gift und Lecks in den Höhlen |
| `scripts/foundation.gd` | Bodenplatten |
| `scripts/machine.gd` | Maschinen: Strom, Wirkung und Aussehen |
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

6. **Mehr Zeit bis zum Gift:** In `poison_cloud.gd` den Wert `DELAY` von `600.0` auf `1200.0` setzen.
7. **Eigenes Ziel:** In `goals.gd` eine Zeile mit `_add(...)` ergänzen, zum Beispiel 50 Eisenbarren sammeln.
8. **Eigene Lichtfarbe:** In `lamp.gd` bei `State.GOOD` die Farbe ändern. Die drei Zahlen sind Rot, Grün und Blau von 0 bis 1.
9. **Reichere Ernte:** In `machine.gd` den Wert `HARVEST` von `2.0` auf `4.0` setzen.

## Tests

```
godot --headless --path . --script res://tests/test_building.gd
godot --headless --path . --script res://tests/test_air.gd
godot --headless --path . --script res://tests/test_world.gd
godot --headless --path . --script res://tests/test_factory.gd
godot --headless --path . --script res://tests/test_garden.gd
```

## Verwendete Software

[Voxel Tools for Godot](https://github.com/Zylann/godot_voxel) 1.7 von Marc Gilleron,
Lizenz in `addons/zylann.voxel/LICENSE.md`. Enthalten sind nur die Dateien für Windows und Linux (64 Bit).
