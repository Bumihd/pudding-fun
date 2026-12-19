# Pudding Fun 🐕

![Pudding, der gelbe Pixel-Hund, mit Spielzeug, Katze und Schmetterling](docs/pudding.png)

> **Kleines Spaßprojekt.** Pudding ist ein Hobby-Experiment. Kein Produkt, kein Support, keine
> Garantie, dass alles auf jedem Mac läuft. Issues und Ideen sind trotzdem willkommen.
>
> *A small fun project: a pixel dog that lives on your macOS desktop, jumps onto your windows
> and plays five little minigames with you. No camera, no microphone, no network.*

Pudding, der gelbe Pixel-Hund, wohnt unten rechts auf deinem Mac-Desktop. Er läuft herum,
springt auf Fensterkanten, lässt die Beine baumeln, schläft auf dem Dock, frisst Knochen und
fliegt ab und zu im Regenbogen über den Bildschirm. Wenn du Lust auf eine Pause hast, spielt
er mit dir: fünf kleine Minigames direkt auf dem Bildschirm.

Die schlaue Schwester-Version mit Kamera, Mikrofon, LLM und Chat ist **Pudding Smart**
(eigenes Repo). Pudding Fun braucht nichts davon: kein Python, keine Kamera, kein Mikrofon,
kein LM Studio, kein Netzwerk.

```
pet/      Godot 4: durchsichtiges Overlay, Hund mit Plattform-Physik, Sprüche, Minigames
helper/   kleiner Swift-Helper: Fensterkanten und Pausen-Erinnerung (JSON über stdout)
art/      Sprite- und Sound-Generatoren (Python/Pillow, nur zum Neuzeichnen nötig)
start.sh  baut den Helper beim ersten Mal und startet den Hund
```

## Starten

Gebraucht werden macOS (getestet auf Apple Silicon), Godot 4 (getestet mit 4.8)
unter `/Applications` oder `~/Applications` (oder `GODOT=...`) und `swiftc` aus den Xcode Command
Line Tools (`xcode-select --install`). Godot gibt es als Zip unter
[godotengine.org/download](https://godotengine.org/download/macos/). Die Sprüche sind auf Deutsch.

```bash
git clone <dieses-repo> pudding-fun && cd pudding-fun
```

```bash
./start.sh
```

**Doppelklick-Start:** `./install_launcher.sh` legt `Pudding Fun.command` mit Pudding als Symbol
auf den Schreibtisch. Das Terminal-Fenster offen lassen.

## Bedienung

| Was | Wie |
|---|---|
| Streicheln | Klick auf Pudding |
| Hochheben, werfen | gedrückt halten und ziehen, loslassen |
| Spiele | Doppelklick auf Pudding |
| Menü | Rechtsklick: Spiele, Komm her, Rolle, Sitz, Regenbogen, Schlafen, Stumm, Beenden |
| Füttern | im Menü den Knochen packen und auf Pudding fallen lassen |
| Spiel beenden | Esc oder Rechtsklick |

Klicks gehen überall durch, außer direkt auf Pudding. Während eines Spiels gehört der ganze
Bildschirm dem Spiel, danach ist sofort wieder alles klickbar.

## Minigames

| Spiel | Worum es geht |
|---|---|
| **Leckerli-Regen** | Pudding folgt der Maus und fängt Knochen, Kekse und Würstchen. Klick = Sprung, in der Luft gefangen gibt Bonus. Socken meiden! 45 s. |
| **Ball werfen** | Ball packen, Schwung holen, loslassen. Er springt über Boden, Ränder und Fensterkanten. Pudding rennt hinterher und bringt ihn zurück. Luftfänge und weite Würfe zählen mehr. 60 s. |
| **Verstecken** | Pudding versteckt sich hinter einem deiner Fenster oder am Bildschirmrand, nur die Schwanzspitze wedelt hervor. Finden und anklicken, je schneller desto mehr Punkte. 5 Runden. |
| **Schmetterling jagen** | Der Schmetterling folgt deiner Maus, Pudding jagt ihn und wird immer schneller. 3 Leben, 60 s durchhalten gibt Bonus. |
| **Katzen-Alarm im All** | Oben marschiert eine Horde Katzen, Pudding wirft von unten Pudding-Schüsselchen. Katzen spucken Haarknäuel, Kater Kuno mit Krone bringt 100 Punkte. Klick oder Leertaste wirft. Wellen, 3 Leben. |

Rekorde bleiben lokal gespeichert (Godot-Benutzerordner, `highscores.json`).

## Einstellen

`config.json`: Zuhause (`home`), Lautstärke (`sound`, nur ein „Wuff“ bei Komm her und ein
Fiepen beim Klick), Pausen-Erinnerung (`break`, Ball nach 90 min ohne Pause), Tagesrhythmus
(`daily`), Regenbogen-Abstand (`rainbow`), Spruch-Abstand (`speech`).

Sprüche stehen in `pet/data/lines.json` (8 Varianten pro Ereignis, höchstens 8 Wörter).

## Eigene Grafiken

Alle Sprites sind per Code gezeichnet und liegen als PNG unter `pet/sprites/` (Hund) und
`pet/sprites/game/` (Spiele). In Aseprite einfach gleichnamig überschreiben. Neu erzeugen
(überschreibt eigene PNGs!):

```bash
./start.sh --sprites
```

## Privacy

Pudding Fun nimmt nichts auf und schickt nichts weg. Der Swift-Helper liest nur Position und
Größe der Fenster (keine Inhalte, keine Titel), welche App vorne ist (damit sie nach einem Klick
auf Pudding den Fokus zurückbekommt) und wie lange Maus und Tastatur unbenutzt sind.
Es gibt keine Netzwerkverbindungen und keine Log-Dateien.

## Lizenz

[MIT](LICENSE). Alle Sprites und Sounds sind per Code erzeugt (`art/`), ohne fremdes Material.
Pudding läuft auf der [Godot Engine](https://godotengine.org) (MIT).

## Tests

```bash
~/Applications/Godot.app/Contents/MacOS/Godot --headless --path pet -s res://tools/test_physics.gd
~/Applications/Godot.app/Contents/MacOS/Godot --path pet -s res://tools/test_games.gd
```
