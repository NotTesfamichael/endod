# How Endod looks

The app in `Sources/EndodApp` is the design. `design/game/` is the approved sketch it was built from. This page says why it looks that way, so new pages fit in.

**For:** a developer whose disk is full and who wants to know exactly what will happen before it does.
**Feel:** woven, warm and playful, like a game, but every picture is drawn from real facts. Never alarming.

## The idea
Endod is a soapberry used to wash clothes. The Overview is woven cloth (tibeb): each band is one real thing, as long as its size on disk.

Every other page has two looks, chosen at the bottom of the window or in the View menu:
- **Bubbles** (the default): each thing is a see-through soap bubble as big as the space it takes: a tint of its colour with a quiet knit inside, a slow swirl of soap-film colours at the rim, a fine mesh that makes it round, and windows reflected on top. A chosen bubble grows and pushes its neighbours aside.
- **Blocks**: each thing is a separate rounded tile, as big as the space it takes, with a small gap and its own shadow.

Every name and size is printed on the thing itself, so nothing needs hovering. Long names get two lines, broken at spaces or just before - _ . and, if still too long, lose their middle but keep the end and the file type. Things too small to read are grouped into one "more". Switches show On or Off and go pale when off.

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
- The cat at the top of the sidebar is Endod's mark: a black cat peeking up, with round eyes, a heart nose and long whiskers. Her eyes follow the pointer anywhere in the window; when it rests she looks around, blinks, flicks an ear and twitches her whiskers. The app icon is the same cat on a paper tile.
- Scanning knits the Overview cloths: plain rows grow while a section is still being read, then its colours knit down over them. Each cloth's yarn ball rolls about the floor feeding its shuttle, and rolls home when the cloth is done.
- Pages appear at once: no page cards, no entrances.
- Bubbles and blocks can be dragged. Dropped on another they swap places; a bubble dropped on empty space stays there. Endod keeps the layout per page (View › Put Bubbles and Blocks Back undoes it).
- On Bubbles and Blocks, pointing at a thing lifts it (bubbles also nudge their neighbours aside), choosing it pops it with a few drops and the size rising, and something that can't be chosen shakes. Bubbles drift a few points up and down.
- Cleaning sends coins to the meter, pops each size, and ends with a stamp. A dry run only tugs the cloth.
- The stage draws at the screen's rate while something moves, and stops when Endod isn't in front. Reduce Motion turns all of it off.

## First open
A short tour lights up one part of the window at a time: choosing, dragging, the Look switch, Dry run, and who made Endod. It shows once; Help › Show the Tour brings it back.

## Sound
Short made-up tones, quiet. Off when the app isn't in front, with Reduce Motion, or with the Sound switch.

## Words
Buttons are verbs that say what happens: "Run preview", "Uninstall", "Move to Trash". Results say what really happened, never what was asked for.

## Pointer
Ink arrow, a pointing hand on anything you can click, a bar on text. The app menu switches back to the macOS pointer.
