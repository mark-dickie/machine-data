# Machine Data

Machine Data is a menu bar app for the Mac that answers one question: is this Mac working hard, and which app is doing it?

It keeps a small readout in the menu bar. Click the readout and a panel drops down with a tile for each of seven parts of the Mac: processor, graphics, memory, storage, network, power and heat. When a part comes under strain, the panel says so in words and names the app responsible, for example "Processor working hard: Xcode is using 14.2 of 18 cores".

<p align="center">
  <img src="docs/images/panel-calm.png" width="360" alt="The panel on a calm Mac, in light mode. Seven tiles, each leading with its own figure: Processor 6%, Memory 29.5 of 64 GB, Graphics 2%, Network 74 KB/s down, Storage 382 of 994 GB used, Power 9.7 W in use, Heat 43° chip.">
  <img src="docs/images/panel-working-hard.png" width="360" alt="The panel in dark mode with the processor working hard. A yellow notice at the top reads: Processor working hard, Xcode is using 14.2 of 18 cores. The Processor tile shows 86% and a graph that climbs to it.">
</p>

The app drew the pictures on this page itself, from example readings of a made-up Mac. Nothing in them comes from a real one.

## The menu bar readout

<p>
  <img src="docs/images/readout-calm.png" width="244" alt="The menu bar readout on a calm Mac: a small bar, the word Processor and 6%, then a second bar, the word Memory and 46%.">
  <img src="docs/images/readout-working-hard.png" width="244" alt="The menu bar readout on a dark menu bar with the processor working hard: the Processor bar is yellow and reads 86%.">
</p>

Each part in the readout is a small level bar with its name beside it and its number under the name. Processor and Memory show to begin with. You choose which of the seven parts show in the panel's settings.

A calm part is drawn in the menu bar's own colour. A part under strain colours its bar: yellow for the first step, red for the second. If a part you have not put in the readout comes under strain, a small dot appears beside the readout. Rest the pointer on the readout and a tooltip names any part under strain and gives the readings of the parts you chose.

<p>
  <img src="docs/images/readout-four-parts.png" width="508" alt="The menu bar readout showing four parts: Processor 6%, Graphics 2%, Memory 46% and Network 74 KB/s.">
</p>

On a Mac with a camera cut-out in the screen, macOS hides a menu bar item that is too wide to sit beside the cut-out. Machine Data measures the room to the right of the cut-out and shows only the first of your choices that fit. The settings then say how many fit. A Mac with no cut-out has no such limit.

## When a part counts as under strain

Each figure, and the words beside it, use the average of the last five readings (about ten seconds), so one busy moment does not raise an alarm.

| Part | First step | Second step |
| --- | --- | --- |
| Processor | "working hard" at 80% busy | "at its limit" at 95% |
| Graphics | "working hard" at 85% busy | "at its limit" at 97% |
| Memory | "running short" when macOS reports high memory pressure | "almost gone" when it reports critical pressure |
| Storage | "filling up" at 10% free | "almost full" at 5% free |
| Power | "battery low" at 20% charge, off the charger | "battery almost empty" at 10% |
| Heat | "running hot" when the chip reaches 95° | "running very hot" at 105° |
| Network | never | never |

## Install

There is no ready-built download. The app is not signed with an Apple developer certificate, so macOS would refuse to open a copy downloaded from the internet. You build it on your own Mac, which takes about a minute.

You need:

- A Mac with Apple silicon. Intel Macs are untested, and the heat and fan readings rely on sensors that Apple silicon Macs have.
- macOS 14 or later. It has been built and run on one Mac only: a MacBook Pro with an M5 Pro chip on macOS 27.2.
- Xcode 27 or later. The app uses a menu bar feature that arrived with macOS 27, and an older Xcode cannot build it. On macOS 14 to 26 the app falls back to the readout's own click.

Steps:

1. Get the code.

   ```sh
   git clone https://github.com/mark-dickie/machine-data.git
   cd machine-data
   ```

2. Build the app, put it in the Applications folder and start it.

   ```sh
   scripts/build-app.sh --install
   ```

   The last line printed is `Installed and started /Applications/Machine Data.app`, and the readout appears in the menu bar showing Processor and Memory.

If something goes wrong:

- **The script says a file "is not Machine Data, so it was left alone".** Something else named `Machine Data.app` is in the Applications folder. The script only ever replaces a copy of this app. Move the other thing away and run the script again.
- **The script fails while copying into the Applications folder.** Your account cannot write there. Run `scripts/build-app.sh` with no option and move `build/Machine Data.app` to a folder you own. macOS may refuse Open at login for an app kept outside the Applications folder.
- **The readout does not appear.** The menu bar has no room beside the camera cut-out for even the first part. Quit another menu bar app to make room.

## Use

- **Open the panel:** click the readout. Click it again, or click anywhere outside the panel, to close it.
- **Choose what the menu bar shows:** click Settings at the foot of the panel, then tick the parts under "Show in the menu bar". "Numbers beside the bars" turns the numbers off and on.
- **Start it with the Mac:** switch on "Open at login" in the same settings. macOS may ask you to allow it under System Settings, General, Login Items.
- **Quit:** click Quit at the foot of the panel.

<p>
  <img src="docs/images/settings.png" width="380" alt="The settings at the foot of the panel. Under the heading Show in the menu bar are tick boxes for Processor, Graphics, Memory, Storage, Network, Power and Heat, then Numbers beside the bars, an Open at login switch, and the buttons Close settings and Quit.">
</p>

## What it reads and what it leaves alone

Everything is read on the Mac and stays on the Mac.

- **No network connections.** The app contains no networking code. The network tile shows speeds that macOS already counts for each connection.
- **No administrator password and no privacy permissions.** It does not ask for Accessibility, Screen Recording or Full Disk Access.
- **Running apps are listed only while the panel is open.** The app runs macOS's `/bin/ps` to find which apps are using the processor and memory. The names are shown in the panel and are not stored or written to the log.
- **Clicks, not keys.** While the panel is open the app watches for a mouse click outside it, only to close the panel. It cannot see what you type.
- **What it stores:** your settings (the parts you ticked, numbers on or off, and the largest charger it has seen, which sets the scale of the power bar). Remove them with `defaults delete com.cayman.machinedata`.
- **What it logs:** which parts the readout is showing and where the panel opened, in the macOS log under `com.cayman.machinedata`.

Three things to weigh before you run it:

- **It is not sandboxed.** Reading the sensors and listing running apps is not possible from inside the macOS app sandbox.
- **It uses Apple interfaces that are not public** for temperatures, fan speeds and power draw. A macOS update can change them. If one goes missing the reading shows as "–", and the rest of the app carries on.
- **It is signed for your Mac only**, with the hardened runtime switched on, when you build it. Nobody has notarised it, and it cannot go on the App Store.

To report a security problem, see [SECURITY.md](SECURITY.md).

## What it costs to run

The app takes a reading every two seconds. Over a run of two and a quarter hours on the Mac it was built on, it used 1.4% of one processor core on average and about 95 MB of memory.

## Remove it

1. Open the panel, click Settings and switch off "Open at login".
2. Click Quit.
3. Move `/Applications/Machine Data.app` to the Bin.
4. Remove its settings:

   ```sh
   defaults delete com.cayman.machinedata
   ```

## Limits

- It has been run on one Mac: a MacBook Pro with an M5 Pro chip on macOS 27.2. Readings that a Mac does not have (a battery, fans, a camera cut-out) are left out or shown as "–", but that has not been tried on such a Mac.
- Heat shows one temperature for the chip. Apple does not document the sensor names for separate processor and graphics temperatures on this chip, so they are left out.
- Graphics shows how busy the graphics processor is and the memory it holds, not which app is using it.

## Change it

[CONTRIBUTING.md](CONTRIBUTING.md) has the commands to build and test, the options for drawing pictures of the app, and where the design notes are.

## Licence

[MIT](LICENSE). Machine Data is not affiliated with or endorsed by Apple. Mac and macOS are trademarks of Apple Inc.
