# How Endod looks

The app in `Sources/EndodApp` is the design. `design/game/` is the approved sketch it was built from. This page says why it looks that way, so new pages fit in.

**For:** a developer whose disk is full and who wants to know exactly what will happen before it does.
**Feel:** woven, warm and playful, like a game, but every picture is drawn from real facts. Never alarming.

## The idea
Endod is a soapberry used to wash clothes. Every page is a piece of woven cloth (tibeb). Each band of the weave is one real thing: a cache, a project, an app, a setting. Its size is its size on disk.

**Tomato means "this goes", and nothing else.** The tomato parts of a cloth are what will be removed. Everything that stays uses the page's own colors.

## Color
All colors are in `Theme.swift` (`Ink`). Three grounds ("dresses"):
- Paper: Overview, Caches, Projects, Files.
- Dark: Startup, Security, Tweaks, Autopilot.
- Sand: Disk map, Apps, AI, History.

Ink outlines and hard offset shadows everywhere. No soft shadows, no gradients for decoration.

## Type
SF Pro only. Titles in compressed black capitals. Labels in SF Mono capitals with a little tracking. Rows at 13 to 14 points. Numbers that change use equal-width digits.

## Layout
The window is always 1200 × 760. Sidebar 216, the stage 560, the panel 421, the ink footer 44. The stage draws the picture; the panel holds the facts, the list and the one main button. The footer shows the same action typed as a command, then Dry run and Sound.

## Motion
- The soapberry hops down the sidebar to the page you open and watches the pointer.
- Scanning knits the Overview cloths: plain rows grow while a section is still being read, then its colours knit down over them. Each cloth's yarn ball rolls about the floor feeding its shuttle, and rolls home when the cloth is done.
- Each page arrives its own way, and a page card crashes in. You can grab it and throw it; it falls away by itself.
- Cleaning sends coins to the meter, pops each size, and ends with a stamp. A dry run only tugs the cloth.
- The stage draws at the screen's rate while something moves, and stops when Endod isn't in front. Reduce Motion turns all of it off.

## Sound
Short made-up tones, quiet. Off when the app isn't in front, with Reduce Motion, or with the Sound switch.

## Words
Buttons are verbs that say what happens: "Run preview", "Uninstall", "Move to Trash". Results say what really happened, never what was asked for.

## Pointer
Ink arrow, a pointing hand on anything you can click, a bar on text. The app menu switches back to the macOS pointer.
