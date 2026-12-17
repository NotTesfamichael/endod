# Endod design: woven game

All 12 pages, open `index.html` in a browser. Made-up data, nothing touches the Mac.

## Look
- Colors: paper `#f7ecd3`, ink `#2b1f1c`, tomato `#ff5b35`. Tomato only ever means "this goes".
  What stays is woven in cobalt `#3b4ba3`, forest `#3e6b3c`, teal `#4f9a92`, marigold `#e9b231` and purple `#7b5ea7`.
- Grounds: paper for Overview, Caches, Projects, Files. Dark cloth with gold for Startup, Security, Tweaks, Autopilot. Sand for Map, Apps, AI, History.
- Shapes: 3px ink borders, hard offset shadows, chunky buttons with a bottom bevel, a dark stats bar on every page.
- Art: smooth shapes, never pixels. Every shape on the stage gets an ink outline and a hard shadow, plus a twill thread texture.
- Patterns (`band()` in scenes.js): stepped diamonds with a bowtie, chevrons, the meskel knot, triangle borders, arrows, with netela dashes at the edges.
- Type: SF Pro only. Titles heavy, condensed, capitals (Swift: `.system(weight: .black).width(.condensed)`). Labels and commands SF Mono.

## Game moments
- Page change: the soapberry hops down the sidebar to the page, and the page card crashes in like a real object.
  It bounces off the floor and walls and shakes the window. You can grab it, swing it and throw it. A tap flicks it away, and left alone it falls out after a moment.
- Every page opens its own way:

| Page | Card | Picture | Panel |
|---|---|---|---|
| Overview | slams down | cloths drop onto the rod and bounce | rises |
| Caches | drops flat | the netela unrolls from the rod | drops |
| Projects | swings on a pin, then falls | ferns spring out of the basket | pops |
| Files | slides in and hits the wall | tiles twist in | slides |
| Disk map | thrown spinning | the quilt zooms out into place | zooms |
| Apps | launched up from below | stars spin in | spins |
| AI | falls tilted | the panel unrolls with a wobble | curtain |
| Startup | swings from the right | the strings stretch taut | slides |
| Security | slams down | the pendant swings in | drops |
| Tweaks | thrown spinning | patches flip over | flips |
| Autopilot | slides in | the loom bounces up from below | rises |
| History | launched up from below | tassels drop and stretch | curtain |

- Numbers in the stats bar count up when a page opens. Dark pages get a dark card.
- The soapberry watches the pointer, blinks, flinches when the card crashes, and cheers while cleaning.
- Cleaning: each item gives a score number with a combo count, gold coins fly into the free-space meter, then a "Clean!" stamp with confetti.
- Short 8-bit sounds, off with the Sound switch. Reduced motion turns all of it off.

## Pages
| Page | Picture |
|---|---|
| Overview | Seven cloths on a rod. Cleaning pulls bands out into a ball of thread |
| Caches | One big netela, each band a cache |
| Projects | Ferns from a mesob basket. Old projects turn yellow, cleaning blows the leaves away |
| Files | Spiral tiles. Copies are tied together |
| Disk map | A quilt of woven patches you can go into |
| Apps | Star crosses. Uninstalling folds the petals |
| AI | A front panel, features hang as tassels |
| Startup | Bead strings, slack when off |
| Security | A gold pendant, a loose piece until it's fixed |
| Tweaks | Embroidered patches, a chalk outline when off |
| Autopilot | A loom that weaves by itself |
| History | Tassels that are pulled back up when put back |

Pictures: `?t=2#projects` skips ahead to a page, `&card=2&ct=.5` shows page 3 with its card half a second in, `&go=3` shows a clean, `&ask` the review.
