# Endod (እንዶድ)

A fast, native Mac cleaner for developers. It finds caches, old `node_modules`, large files, exact copies, unused apps and leftovers. It also controls background items, Apple Intelligence and hidden macOS settings. It shows what it will do first, and it never uses the internet.

Needs macOS 15 or later, on Apple silicon or Intel.

## Build
```
scripts/build-app.sh
open build/Endod.app
```
Needs Xcode 16 or later, or its command line tools.

## Install on another Mac
Endod has no paid Apple certificate, so macOS asks once:
1. Copy `Endod.app` to Applications and open it. macOS says it can't check it.
2. Open System Settings, Privacy & Security, scroll down and click **Open Anyway**.
3. Optional: turn Endod on under Full Disk Access to include Safari and the Trash. Because there is no certificate, macOS asks for this again after each new build.

## First use
Dry run is on, so nothing can be removed. Scan, look around, press Preview. When you're ready, turn off Dry run at the bottom of the window.

## Command line
In the app's menu, choose **Install the endod Command…**. Then type `endod` in Terminal. Nothing changes without `--run`.
