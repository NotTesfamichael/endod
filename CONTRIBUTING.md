# Contributing to Endod

Thanks for helping. Issues and pull requests are welcome.

## Reporting a problem

Open an issue with your macOS version, your Mac (Apple silicon or Intel), what you did, and what happened. A screenshot helps. If something was removed that shouldn't have been, say so in the title.

## Making a change

1. Fork the repository and make a branch.
2. Build and test:
   ```sh
   swift build
   swift test
   scripts/build-app.sh --fast && open build/Endod.app
   ```
3. Keep the change focused, and describe what it does and how you tested it in the pull request.

## Where things are

- `Sources/EndodCore`: the engine. Scanning, rules, safety and cleaning.
- `Sources/endod`: the command line tool.
- `Sources/EndodApp`: the SwiftUI app. It contains no cleaning logic.
- `Tests/EndodCoreTests`: tests. They only touch temporary folders they create.
- `design/DESIGN.md`: how the app looks and why.

## Rules that keep people's files safe

These are not negotiable. A pull request that weakens one won't be merged.

- The app sends item IDs to the engine, never paths. The engine finds the paths itself.
- Dry run is the default. The command needs `--run` to change anything.
- Links are never followed. Paths are checked again immediately before deleting.
- Keys, keychains, cloud folders, and the home and Library folders themselves are always refused.
- A cache is skipped while its app is running or one of its files is open.
- Only caches that rebuild are deleted. Everything else goes to the Trash, unless the person chooses Delete permanently when uninstalling.
- Changes to the Mac ask for Touch ID or the password first. Apps are asked to quit, never forced.
- Report only what really happened, with the reason for anything skipped.
- No network code, no analytics, and no third-party packages.
- Never test real cleaning on your own files. Tests use temporary folders.

## Style

Plain words, sentence case, short. Buttons are verbs. Say what happens and whether it can be undone. Nothing from one computer (a name, path or size) goes in the code: everything is found by rule.

By contributing, you agree that your contribution is licensed under the [MIT license](LICENSE).
