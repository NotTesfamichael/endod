# Endod: build plan

A native Mac cleaner for developers, written from scratch in Swift. One app, plus the `endod` command.

## Rules for the whole build
- Every line of code and text is written for Endod. No third-party packages.
- No network access, accounts or analytics.
- SF Pro, macOS 15 or later, Apple silicon and Intel, signed locally without a certificate.
- The app starts in dry-run mode. Real cleaning is a switch you turn on yourself.

## Steps
1. **Project:** Swift package with three parts (engine, command, app), tests, git.
2. **Scanner:** one parallel pass over the home folder with `getattrlistbulk`. Every page reads from that one pass.
3. **Safety:** approved folders, protected folders, no links, checks repeated at the moment of deleting.
4. **Caches and Projects:** rules for developer tools, browsers, Xcode, apps and system files; `node_modules` by project.
5. **Cleaning:** dry run, Trash, receipts, History with put back.
6. **Files, Disk map, Apps:** large files, exact duplicates, old downloads, map, uninstall with leftovers.
7. **Control:** Startup items, Security checks, Tweaks, Apple Intelligence.
8. **Autopilot:** weekly clean-up, low-space warning, tweak check, menu bar.
9. **App window:** following `design/DESIGN.md`, with the gold pool drawn in Metal.
10. **Finish:** tests, speed check, universal build, install steps.

## Speed targets
- `~/Library/Caches` (about 245,000 items): under 2 s. `du` takes 5.9 s on the same Mac.
- Window open in under 0.5 s. Animation at 60 fps, paused when the window is hidden.

## Known limits
- Apple Intelligence models belong to macOS. Endod can turn features off; only macOS can delete the models.
- Without a certificate, another Mac asks you to allow Endod the first time, and Full Disk Access may need granting again after an update.
