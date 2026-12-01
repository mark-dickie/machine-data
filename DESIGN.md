---
name: Machine Data
description: A native macOS menu bar panel with one rounded tile for each part of the Mac, each leading with its own figure.
platform: "native macOS (SwiftUI and AppKit). Values are SwiftUI points and system fonts, not CSS. px below means points."
colors:
  data-blue: "#257DE0"
  data-blue-dark: "#338CED"
  memory-macos-aqua: "#00B894"
  memory-macos-aqua-dark: "#00A888"
  memory-compressed-violet: "#6A4CE2"
  memory-compressed-violet-dark: "#9887EF"
  strain-yellow: "#FBB315"
  strain-red: "#DC3C3D"
  tile-light: "rgba(255, 255, 255, 0.5)"
  tile-dark: "rgba(255, 255, 255, 0.07)"
  tile-edge-light: "rgba(255, 255, 255, 0.6)"
  tile-edge-dark: "rgba(255, 255, 255, 0.09)"
  newest-point-ring-light: "#FFFFFF"
  newest-point-ring-dark: "#2C2C2E"
  empty-track: "rgba(128, 128, 128, 0.12)"
  hairline: "rgba(128, 128, 128, 0.10)"
typography:
  leading-figure:
    fontFamily: "system (SF Pro)"
    fontSize: "36px"
    fontWeight: 700
    fontFeature: "tabular numerals"
  leading-figure-note:
    fontFamily: "system (SF Pro)"
    fontSize: "18px"
    fontWeight: 500
  tile-figure:
    fontFamily: "system (SF Pro)"
    fontSize: "19px"
    fontWeight: 600
    fontFeature: "tabular numerals"
  tile-figure-wide:
    fontFamily: "system (SF Pro)"
    fontSize: "17px"
    fontWeight: 600
    fontFeature: "tabular numerals"
  figure-note:
    fontFamily: "system (SF Pro)"
    fontSize: "11.5px"
    fontWeight: 500
  tile-title:
    fontFamily: "system (SF Pro)"
    fontSize: "12px"
    fontWeight: 600
  notice-headline:
    fontFamily: "system (SF Pro)"
    fontSize: "13px"
    fontWeight: 600
  notice-cause:
    fontFamily: "system (SF Pro)"
    fontSize: "12px"
    fontWeight: 400
  strain-words:
    fontFamily: "system (SF Pro)"
    fontSize: "11.5px"
    fontWeight: 500
  body:
    fontFamily: "system (SF Pro)"
    fontSize: "11.5px"
    fontWeight: 400
  detail:
    fontFamily: "system (SF Pro)"
    fontSize: "11px"
    fontWeight: 400
    fontFeature: "tabular numerals"
  key:
    fontFamily: "system (SF Pro)"
    fontSize: "10.5px"
    fontWeight: 400
    fontFeature: "tabular numerals"
  caption:
    fontFamily: "system (SF Pro)"
    fontSize: "10px"
    fontWeight: 400
  graph-label:
    fontFamily: "system (SF Pro)"
    fontSize: "9.5px"
    fontWeight: 400
    fontFeature: "tabular numerals"
rounded:
  core-bar: "2px"
  menu-bar-bar: "1.5px"
  tile: "14px"
  panel: "20px"
  bar: "999px"
spacing:
  tile-gap: "8px"
  tile-padding: "12px"
  edge: "12px"
  row-gap: "5px"
  panel-width: "380px"
  content-width: "356px"
  tile-inner-width: "332px"
  half-tile-width: "174px"
  bar-height: "6px"
components:
  tile:
    backgroundColor: "{colors.tile-light}"
    rounded: "{rounded.tile}"
    padding: "{spacing.tile-padding}"
  panel:
    rounded: "{rounded.panel}"
    width: "{spacing.panel-width}"
    padding: "{spacing.edge}"
  graph-processor:
    height: "60px"
  graph-half:
    height: "40px"
  meter:
    backgroundColor: "{colors.empty-track}"
    rounded: "{rounded.bar}"
    height: "{spacing.bar-height}"
  meter-row:
    backgroundColor: "{colors.empty-track}"
    rounded: "{rounded.bar}"
    height: "4px"
    width: "70px"
  memory-bar:
    backgroundColor: "{colors.empty-track}"
    rounded: "{rounded.bar}"
    height: "8px"
  core-bar:
    backgroundColor: "{colors.empty-track}"
    rounded: "{rounded.core-bar}"
    height: "12px"
  strain-notice-yellow:
    backgroundColor: "{colors.strain-yellow}"
    rounded: "{rounded.tile}"
    padding: "10px 12px"
  strain-notice-red:
    backgroundColor: "{colors.strain-red}"
    rounded: "{rounded.tile}"
    padding: "10px 12px"
---

# Design system: Machine Data

Platform note: this is a native macOS app, so the tokens are SwiftUI values in `Sources/MachineData/Theme.swift`, the system font and the system popover material. There is no CSS. The frontmatter uses CSS-style strings only because the format needs them; "px" means points. The graph heights listed are the whole graph view, which includes a 12 pt label strip at its top, leaving a 48 pt (processor) or 28 pt (half tile) plot area. The notice colours in the frontmatter are the solid strain colours; the notice paints them at 50% (yellow) or 36% (red) opacity. Light and dark values are listed as separate tokens where the source switches by appearance.

## Overview

**Creative north star: a Control Centre style panel, with one rounded tile for each part of the Mac.**

On 2 December 2026 the user chose this look from three coded mock-ups shown beside the earlier flat list. Each tile leads with its own figure, and every reading is on show all the time. The panel is still the system's own popover material, follows light and dark mode and uses the system font throughout; the tiles are a lighter step of that material. It does not offer a themed world, a hero graphic or a dark dashboard.

Density is moderate: 380 pt wide, 12 pt edges, 8 pt between tiles, 12 pt inside a tile. Depth is one step of tone plus a hairline edge and a very faint shadow under each tile. Readings tick every two seconds with no animation flourish.

**Key characteristics:**
- System popover material behind, rounded tiles on it, system sans, no custom face.
- The processor's figure is the panel's one large figure: 36 pt bold, nearly twice any other tile's.
- One blue carries every graph, meter and core bar; memory adds aqua and violet.
- Warm colours mean strain and nothing else, and always with words and a shape-changing mark.
- Every graph says in its own label what its top means.
- Every bar sits on one neutral empty track.

## Colors

Cool colours carry readings; warm colours carry strain. The data colours come from a validated chart palette, and the memory trio was checked for colour-blind safety on adjacent pairs in light and dark. The two strain colours are that palette's warning and critical status colours. All data colours switch between a light and a dark value; the strain colours are one value for both appearances.

### Primary
- **Data blue** (#257DE0 light, #338CED dark): every graph line and its wash, every meter fill, every core bar, the "Apps" memory segment, and the newest-point dot on a graph. A meter keeps this blue while its part is calm.

### Secondary
- **Memory aqua** (#00B894 light, #00A888 dark): the "macOS" memory segment only.
- **Memory violet** (#6A4CE2 light, #9887EF dark): the "Compressed" memory segment only.

### Tertiary (strain)
- **Caution yellow** (#FBB315): the first level of strain (working hard, running short, filling up, low, running hot).
- **Critical red** (#DC3C3D): the second level (at its limit, almost gone, almost full, almost empty, running very hot).

### Neutral
- **Popover material**: the system `popover` material behind the window, blending with whatever is behind the panel. No fixed background value.
- **Tile**: white at 50% in light, white at 7% in dark. A lighter step of the material behind it.
- **Tile edge**: white at 60% in light, white at 9% in dark, a 0.5 pt line round the tile.
- **Empty track**: primary ink at 12%. The unfilled part of every bar, so empty reads as empty and not as more data.
- **Hairline**: primary ink at 10%. Graph rules and the one divider inside a tile.
- **Newest-point ring**: white in light, #2C2C2E in dark. The ring round a graph's newest point, so the dot stays clear where it crosses the line.
- **Text**: system primary for figures, names and values; system secondary for every small label, caption, legend, detail and unit. Nothing fainter than the system's secondary ink is used for text. The one deliberate exception in strength is the strain notice's cause line, which is primary ink at 80%, still stronger than secondary.

### Named rules
**The Cool-Reads, Warm-Warns Rule.** Cool colours carry readings. Yellow and red mean strain and appear only with words and a mark whose shape changes (triangle for the first level, octagon for the second).

**The One-Blue Rule.** Every graph, meter and core bar is the same blue. A new reading does not get a new hue; memory's aqua and violet exist only to tell three segments of one bar apart.

**The Same-Words Rule.** A bar's figure and its fill say the same thing, and a figure and the strain words beside it are judged on the same steadied value.

## Typography

**Font:** the macOS system font (SF Pro), set with `.system(size:weight:)`. No custom face is loaded. Every number that updates uses monospaced digits so ticking readings do not jitter.

**Character:** plain and native. A tile's figure is the loudest thing in it; everything else is quiet and regular.

### Hierarchy
- **Leading figure** (bold 700, 36 pt): the processor reading only, with its "%" in 18 pt medium secondary ink. It is the panel's one large figure.
- **Tile figure** (semibold 600, 19 pt in half-width tiles, 17 pt where a tile's heading uses the default): the lead number of every other tile, with its unit or the words that complete it ("GB of 64", "KB/s down") in 11.5 pt medium secondary ink.
- **Tile title** (semibold 12 pt, secondary ink, sentence case): the part's name, beside a small 11 pt system symbol.
- **Notice headline** (semibold, 13 pt): the strain notice's line naming the part, and the machine model in the header.
- **Strain words** (medium, 11.5 pt): "working hard" and its kin, beside the strain mark in a full-width tile's title.
- **Body** (regular, 11.5 pt): app rows and the header's picture of the machine (11 pt, secondary). Notice cause is 12 pt regular at 80% ink with the app's name semibold.
- **Detail** (regular, 11 pt, tabular digits): name and value pairs inside a tile; the name in secondary ink, the value in primary.
- **Key** (regular, 10.5 pt, secondary): the memory key.
- **Caption** (regular, 10 pt, secondary): core group captions such as "12 Performance cores" and the small labels over Heat's readings.
- **Graph label** (regular, 9.5 pt, secondary, tabular digits): what the top of a graph means, and the "hot from" label under Heat's meter.

### Named rules
**The One Large Figure Rule.** Only the processor figure is 36 pt bold. Every other tile's figure is 17 to 19 pt semibold. Readings inside a tile other than its figure are regular weight.

**The Secondary Ink Floor Rule.** Small text uses the system's secondary ink and nothing fainter, so no label drops below a legible contrast on the material.

## Layout

A single column, 380 pt wide, with 12 pt side and bottom edges, 14 pt above the header and 8 pt between blocks. Content is 356 pt wide; a tile's inner width is 332 pt after 12 pt padding. Order from the top: header (model and time since restart, then chip, memory and macOS version), the strain notice (only when something strains), Processor, Memory, then two half-width pairs (Graphics with Network, then Storage with Power), a full-width Heat tile, and last the footer with a Settings button at the left and a Quit button at the right. When Settings is open, a settings tile appears above that row.

Inside a tile the order is fixed: title and figure on one line, then the part's last two minutes or its level bar, then its detail. Graphs run to the tile's edges (the tile's 12 pt padding is cancelled), so the line has the full width. Half-width tiles are 174 pt wide with an 8 pt gutter, and the shorter of a pair grows to match the taller. The three busiest-app rows reserve their full height (14 pt a row, 5 pt apart) so the tile does not jump while apps are measured. The panel is placed 5 pt under the menu bar, kept 8 pt from screen edges, and scrolls when the screen is too short. It opens without taking the place of the app in front.

## Elevation & depth

Mostly tonal, with one faint shadow. The system popover material is the ground; each tile is a lighter step of it with a 0.5 pt lighter edge and a very soft shadow (black at 7%, 1 pt blur, 1 pt down) that lifts it a hair off the material. The window carries the system window shadow. Nothing else is shadowed. Inside a tile, depth is only hairlines: graph rules and one divider.

### Shadow vocabulary
- **Tile lift** (black 7%, blur 1 pt, offset 0 by 1 pt): under every tile, including the settings tile.
- **System window shadow**: supplied by macOS for the panel window.

### Named rules
**The Hairline Depth Rule.** Inside a tile, depth is a 1 pt line at 10% ink and nothing heavier; no nested cards, no inner shadows.

## Shapes

Soft and rounded, from the system's own geometry. The panel has 20 pt corners (a stretched mask over the material). Tiles and the strain notice have 14 pt continuous corners. Horizontal bars are capsules, including the memory bar. Core bars are upright with 2 pt continuous corners. Menu bar bars have 1.5 pt corners. The strain mark is a triangle at the first level and an octagon at the second, drawn as system symbols (white exclamation on red, black on yellow). Part symbols beside tile titles are system symbols (cpu, display, memorychip, internaldrive, arrow.up.arrow.down, bolt, thermometer.medium).

## Components

### Menu bar readout
Shows the parts chosen in the settings tile, in the panel's order, in one picture 22 pt tall. Processor and memory are the starting choice. Every part is drawn the same way, so the menu bar says what each bar is for and how much it reads:

- An upright bar, 5 by 18 pt, filling from the bottom to the part's level (the same level its meter shows in the panel).
- 4 pt to its right, two lines of lettering: the part's name in a word ("Processor") at 8.5 pt medium, at 78% of the ink, and under it the part's number ("23%", "2.4 MB/s", "41 W", "74°") at 11 pt medium with monospaced digits, at full ink. The lines sit far enough apart that the tail of a "y" or "g" clears the number beneath.
- Each kind of number is given the width of the widest it can be, so the readout holds still as readings change. Parts sit 10 pt apart.
- With "Numbers beside the bars" switched off, the name alone sits centred beside its bar. A bar is never drawn without its name.
- While everything is calm it is a template image, so macOS inks it for the menu bar; a bar's empty part is that ink at 30%. A straining part's bar takes the strain colour; its lettering stays in ink. A 5 pt dot in the strain colour appears at the right when a part that is not shown is straining.

**It never slides behind the camera cut-out.** macOS hides a menu bar item whole when it is too wide to clear the cut-out, so the readout measures the room between its own right edge and the end of the cut-out (less its padding and a 6 pt margin) and draws as many of the chosen parts as fit, the last in the list going first. At least the first part always shows, so there is always something to click. On a screen with no cut-out there is no limit. When something is left out, the settings tile says so in words.

### Menu bar choices
In a settings tile that opens above the footer buttons when the footer's "Settings" button is pressed (the button then reads "Close settings"). The tile is headed "Show in the menu bar" in tile-title style and holds a two-column grid of small checkboxes, one per part in the panel's order, then a checkbox "Numbers beside the bars", then, only when the menu bar is short of room, one line in secondary ink saying what has been left out. A hairline and the "Open at login" small switch follow, with a line in secondary ink under it if the setting cannot be changed. The last ticked part cannot be unticked, and its box says why on hover. The menu bar, just above the panel, changes as each box is ticked. All controls are system small controls.

### Tile
A lighter step of the material: white at 50% light or 7% dark, 14 pt continuous corners, 12 pt padding, a 0.5 pt lighter edge and the faint lift shadow. The top line is the part's symbol and name at the left and its figure at the right. The processor's title sits at the top of the line because its tall figure would pull it down; every other title shares a text baseline with its figure. A part that strains shows the strain mark beside its title; full-width tiles also show the strain words, half-width tiles leave the words to the notice.

### Graph
The last two minutes of one reading, newest at the right, drawn straight on the tile with no well behind it and running to the tile's edges. A 1.5 pt round-capped blue line, a blue wash under it fading from 34% to 3%, and a 6 pt blue dot with a 9 pt ring at the newest point. A 12 pt strip sits above the graph's top rule and holds the label that says what the top means ("100%", a speed); the label is 9.5 pt secondary and sits in that strip so a line along the top never runs through it. The top rule is a hairline; the tall processor graph (60 pt in all) also has a middle rule, and the short graphs (40 pt in all, Graphics and Network) have only the top. Always blue; never warm.

### Meter
A capsule: empty track with a fill. 6 pt tall under a half tile's figure (Storage, Power), 12 pt tall box holding a 6 pt meter in the Heat tile, 4 pt tall (70 pt wide) in app rows. Blue while calm; takes the strain colour when its part strains.

### Core meters
One upright bar per core, 12 pt tall, 2 pt apart, in the groups macOS sorts cores into with 10 pt between groups, each with a 10 pt caption beneath. Bars share the tile's inner width.

### Memory bar
A single 8 pt capsule across the tile's inner width, split into Apps (blue), macOS (aqua), Compressed (violet) and the empty track, each segment sized as its share of the whole machine's memory, with 2 pt between segments. Below it a key with 6 pt dots and 10.5 pt secondary text ("Apps 20.1 GB"). Dots are colour keys for a key that also has words. Beneath the app rows, a hairline and the pressure and spill readings as name and value pairs.

### App rows
The three busiest apps in a tile: name at the left (truncating in the middle, regular 11.5 pt), a 4 pt meter 70 pt wide, then the amount in secondary ink with tabular digits in a 62 pt column so meters line up. Each app's bar is its share of what is in use, not of the whole machine: under Processor, its share of the cores now in use; under Memory, its share of the memory in use. While apps are being measured the rows hold their height and a line in secondary ink says so.

### Heat tile
Title and figure (the chip's temperature, with the words "chip"), a row of small readings (label 10 pt secondary over value 12 pt regular), then a meter with a 1 pt tick where the chip counts as hot and the label "hot from" and its figure in 9.5 pt secondary beneath the tick.

### Strain notice
A rounded block (14 pt corners, 12 by 10 pt padding) under the header. Each strained part gets a line: the strain mark, a semibold headline naming the part, and the cause with the app's name in semibold. The wash is the strain colour at 50% for yellow and 36% for red, because yellow is paler and needs more wash to stand out as far. The notice is the only warm block on the panel; the title of a straining part's tile also carries the same mark.

### Footer
Two system buttons on one line: "Settings" at the left (reads "Close settings" while open) and "Quit" at the right. No custom button styling.

## Do's and Don'ts

### Do:
- **Do** use the system font, system materials and system controls for anything new.
- **Do** give a new part its own tile: title with a system symbol, figure at the right, then its graph or level bar, then its detail.
- **Do** colour any new reading's graph or meter with data blue on the empty track (6 pt capsule, 4 pt in rows).
- **Do** put what the top of a new graph means in a label in its own strip above the top rule, and give only a tall graph a middle rule.
- **Do** make an app's small bar its share of what is in use.
- **Do** pair every use of yellow or red with words and the shape-changing mark.
- **Do** keep a bar's figure and fill telling the same story, and judge both and any strain words on the same steadied value.
- **Do** use monospaced digits for any number that updates, and secondary ink for small text.
- **Do** give both appearances a value when adding a data colour, and check adjacent pairs for colour-blind safety.

### Don't:
- **Don't** add a second large figure, enlarge another tile's figure beyond 19 pt, or bold a reading that is not its tile's figure.
- **Don't** use yellow or red for anything but strain, including decoration, selection or emphasis.
- **Don't** add a bar thicker than the memory bar's 8 pt or a second empty-track colour.
- **Don't** introduce a themed world, a hero graphic, or a dark dashboard ground.
- **Don't** set text in anything fainter than the system's secondary ink.
- **Don't** draw a graph's label over its line, or add a heavier border or shadow to a tile.

### Not canonized
- The menu bar readout turns a bar, symbol or dot warm with no words drawn beside it, because the menu bar has no room for them. Its words are one hover away: `AppDelegate.refreshReadout()` sets the readout's tooltip and accessibility label to the strain headline and every chosen reading ("Processor working hard. Processor 96%, memory 61%"). This is an exception for the menu bar only; do not copy colour without visible words onto any other surface.
- Half-width tiles (Graphics, Network, Storage, Power) show the strain mark but not the strain words in their own title; the words are in the notice above. Treated as an accepted consequence of the half-width columns, not a pattern to extend.
- Figure notes and strain words are medium weight, not regular. They are the unit or the words that complete the figure, set with it, so this is recorded as built and not as a licence for other medium-weight readings.
