# How Endod looks

The app in `Sources/EndodApp` is the design. This page says why it looks that way, so new pages fit in.

**For:** a developer whose disk is full and who wants to know exactly what will happen before it does.
**Feel:** clean, calm, playful in motion. Never alarming: no red warnings to make people buy or click.

## The idea
Endod is a berry that makes soap. Space you can get back is gold liquid in a pool. Scanning fills it, cleaning drains it. The pool is the one big moment; everything around it is quiet.

**Gold means space you can get back, and nothing else.** Two exceptions: the prompt sign in the command bar and the failed check on the Security dial.

## Color
All colors come from `Theme` in OKLCH. Each page has one hue and the whole window takes on a little of it. Lightness and strength stay the same, so contrast does too. Never write a color directly in a page.

## Type
SF Pro, the Mac's own font. 11 to 13 points for rows, 17 for panel titles, 27 for page titles, 88 for the one number that matters. Columns of numbers use equal-width digits. Commands use the same font on a dark background.

## Layout
The window is always 1200 × 760 and can't be resized. Rows have fixed columns: the name takes what is left, the label 112, the size 62. While cleaning, every item shows its state and the step it is on.

- Sidebar: pages, with the matching command next to each name. Free space at the bottom.
- Colored header with a small moving scene drawn from real facts, such as one bar for each security check.
- Lists are one white card with lines between the rows. Click a row to open details on the right.
- The bar at the bottom shows the same action as a command, then Dry run, then the main button.

## Motion
Springs for anything the user moves. Scenes draw 15 to 30 times a second, the pool 60 while it moves and 30 when calm. Everything stops when Endod isn't in front, or when Reduce Motion is on.

## Words
Buttons are verbs that say what happens: "Delete models", "Move to Trash". Results say what really happened, never what was asked for. If something can't be selected, its details say why.

## Bubbles
The disk map is a dark stage in both looks, because soap film only shines on dark. Folders are violet, files a little bluer, locked ones grey, chosen ones full of gold. Opening a folder pops its bubble and its contents float out of the same spot. Uninstalling shows one bubble for each app, and it pops when the app is gone. A bubble never pops for something that didn't happen.

## Pointer
Berry arrow, the same arrow with a bubble on things you can click, berry bar on text. The look menu switches back to the macOS pointer.

## Selection
Click a row for its details. With two or more selected, the panel describes the whole selection.
