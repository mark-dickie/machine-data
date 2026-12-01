# Changing Machine Data

## Build and test

You need a Mac with Xcode 27 or later.

```sh
swift build
swift test
```

`swift test` runs 175 tests in about two seconds. Some of them read the real sensors of the Mac they run on, with nothing standing in for the sensors, so they only run on macOS.

To build the app itself:

```sh
scripts/build-app.sh            # makes build/Machine Data.app
scripts/build-app.sh --install  # also replaces the copy in /Applications and starts it
```

## Where things are

| Folder | What is in it |
| --- | --- |
| `Sources/CMachineReadings` | C code that reads the sensors: processor, memory, storage, network, battery, temperatures, fans and power draw. |
| `Sources/MachineDataCore` | The readings, the rules for when a part is under strain, and every word the app shows. No screen code. All the tests are for this. |
| `Sources/MachineData` | The app: the menu bar readout, the panel and its settings. |
| `Tests/MachineDataCoreTests` | The tests. |
| `scripts` | Building the app, drawing the pictures and making the icon. |
| `Support` | The app's `Info.plist` and its icon. |
| `docs` | The word list and the pictures used in the README. |

## Check the app without clicking

The app can print its readings, and draw a picture of itself, from a terminal. Neither puts anything in the menu bar.

```sh
BIN="build/Machine Data.app/Contents/MacOS/MachineData"
"$BIN" --print-readings
"$BIN" --picture panel.png --example working-hard --dark
```

`--picture` writes the panel to the file you name and the menu bar readout to a second file beside it (`panel.readout.png`).

| Option | What it does |
| --- | --- |
| `--example calm` or `--example working-hard` | Draws example readings of a made-up Mac in place of this Mac's own. |
| `--dark` | Draws in dark mode. |
| `--settings-open` | Draws the panel with its settings open. |
| `--show processor,memory,heat` | Puts these parts in the menu bar readout, for this picture only. |
| `--no-numbers` | Leaves the numbers out of the readout. |
| `--room 200` | Pretends there are this many points of room beside the camera cut-out. |
| `--readings 30` | Takes this many readings of this Mac before drawing (three at least, two seconds apart). |
| `--backdrop 232` | Puts a grey from 0 to 255 behind the panel. |
| `--clear-behind-readout` | Leaves the readout's picture without a stand-in menu bar behind it. |

`scripts/make-pictures.sh` redraws the README's pictures this way. `scripts/make-icon.sh` rebuilds the icon from its drawing. Both need ImageMagick (`brew install imagemagick`).

## Rules a change has to keep

- **Every figure is a real reading.** A reading whose meaning is uncertain is left out. Example readings are for pictures only.
- **Nonsense from a sensor is no reading.** A value from a sensor goes through `SensorValue.believable` before it is used, and a figure is turned into a whole number with `Format.whole`, so a Mac that reports nonsense shows "–" and keeps running.
- **No networking code.** The app does not connect to anything.
- **The app stays cheap to run.** It runs all day beside heavy work. Running apps are listed only while the panel is open.
- **One name per thing.** [docs/words.md](docs/words.md) lists the word used for each thing on screen. Use it, and add to it before using a second name.
- **Plain words on screen.** "Processor", "Memory" and "Storage", not abbreviations a newcomer has to decode.
- **Follow the design notes.** [DESIGN.md](DESIGN.md) says what each colour, size and shape means.

## Tests

Tests use Swift Testing in nested suites that read as "given, when, then". Add a test that fails without your change. Do not skip a test.

## Before you send a change

```sh
swift test
shellcheck scripts/*.sh
```

Both run again on GitHub for every pull request.
