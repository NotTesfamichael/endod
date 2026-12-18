# Endod (እንዶድ)

A native macOS cleaner for developers. Named after the Ethiopian soapberry, used for generations to wash clothes. It frees disk space, controls what runs in the background, and changes macOS settings, always showing exactly what it will do first.

Read `PLAN.md` for the build order and `design/DESIGN.md` for the look.

## Originality
Everything here is written for Endod. Don't copy code, text, icons or artwork from other apps, and don't add third-party packages. Build from Apple's documentation and each tool's own documentation.

## Layout
- `Sources/EndodCore`: the engine. No UI imports beyond AppKit for running apps and the Trash.
- `Sources/endod`: the command line tool.
- `Sources/EndodApp`: the SwiftUI app. It contains no cleaning logic.
- `Tests/EndodCoreTests`: tests. They only touch temporary folders they create.
- `scripts/build-app.sh`: builds `build/Endod.app`.

## Commands
- Build: `swift build`
- Test: `swift test`
- App: `scripts/build-app.sh` (add `--fast` for this Mac only), then `open build/Endod.app`
- Disk image to share: `scripts/build-app.sh && scripts/make-dmg.sh` makes `build/Endod.dmg`
- Pictures of every page: `swift build -Xswiftc -DSHOTS`, then run `EndodApp` with `ENDOD_SHOTS` set to a folder
- Speed: `swift build -c release && .build/release/endod bench ~/Library/Caches`

## Safety rules (never weaken these)
1. The app sends item IDs to the engine, never paths. The engine finds the paths itself.
2. Dry run is the default in the app and the command. The command needs `--run` to change anything.
3. Links are never followed. Paths are checked again immediately before deleting, and deleting uses open folder handles, not path strings.
4. Keys, keychains, cloud folders, and the home and Library folders themselves are always refused.
5. A cache is skipped while its app is running or one of its files is open.
6. A tool's own clean command is preferred. Caches that rebuild are deleted; everything else goes to the Trash. The one exception: when uninstalling, the person may choose Delete permanently instead of Move to Trash. It goes to the Trash by the usual checked route first, then only those items are deleted from there, and it says it can't be undone.
7. Autopilot never empties the Trash and only cleans caches the user chose.
8. Cloud files that aren't downloaded are never downloaded by a scan.
9. The old value of a setting is saved before it changes. If it can't be saved, nothing changes.
10. Uninstalling, and every switch that changes the Mac (tweaks, startup items, the firewall, the AI profile and models, Autopilot jobs, undoing from History), asks for the password or Touch ID first. Cancelling changes nothing. Apps are asked to quit, never forced.
11. Files that only look related to an app are shown but never selected.
12. An exact copy is removed only while the copy that stays still exists.
13. Report only what really happened. Show failures and skipped items, with the reason.

Never run `--run` or any real cleaning on the developer's own files while testing. Use temporary folders.

## Universal
Never put a name, path or size from one computer in the code. Everything is found by rule. Missing tools don't show empty rows.

## Speed
- The disk is read once per scan. Pages look sizes up in that result; they never start their own walk of the home folder. After a scan, `Live.swift` re-reads only the folders macOS reports as changed. Only `Engine.apply` may change the scan, on the main thread.
- No work on the main thread longer than a frame. Animations stop when the app isn't in front.
- Measure before and after changing the scanner.

## Writing
Plain words, sentence case, short. Say what happens and whether it can be undone. Buttons are verbs. Gold is used only for space you can get back.

## Security
No network code. Changes to the person's own account ask for Touch ID. Administrator work goes through sudo when Touch ID for sudo is on (Security page, Apple's own /etc/pam.d/sudo_local), so it asks for Touch ID too; otherwise it asks macOS's administrator dialog once (unsigned apps only get the password there), with fixed commands and quoted arguments; that approval is reused only for the same change's commands, for at most two minutes. The AppleScript password prompt is only a fallback. No permanent root helper. Security checks read status and permissions, never the contents of a key.
