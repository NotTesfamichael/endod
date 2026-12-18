<p align="center"><img src="docs/images/icon.png" width="128" alt="Endod"></p>

<h1 align="center">Endod</h1>

<p align="center"><b>A free, open source Mac cleaner.</b><br>
Frees disk space, controls what runs in the background and changes hidden macOS settings.<br>
It always shows exactly what it will do first.</p>

<p align="center">
<a href="https://github.com/NotTesfamichael/endod/releases/latest/download/Endod.dmg"><b>Download for Mac</b></a> ·
<a href="https://nottesfamichael.github.io/endod/">Website</a> ·
<a href="https://github.com/NotTesfamichael/endod/releases">Releases</a>
</p>

![Endod's Overview page](docs/images/overview.jpg)

Endod (እንዶድ) is named after the Ethiopian soapberry, used for generations to wash clothes.

## What it does

- **Caches**: npm, pnpm, Yarn, Bun, pip, uv, Go, Maven, Homebrew, Xcode, browsers and apps. It uses each tool's own clean command where there is one.
- **Projects**: `node_modules`, build folders and DerivedData, by project.
- **Large files**: big files, exact copies and old downloads.
- **Apps**: uninstall an app with its settings, data and helpers. Move to Trash, or Delete permanently.
- **Disk map**: what fills any folder.
- **Startup**: login items, launch agents and background helpers.
- **Security**: FileVault, firewall, Gatekeeper and SSH key permission checks.
- **Tweaks and AI**: hidden macOS settings, and Apple Intelligence with its models.
- **Autopilot and History**: scheduled sweeps of chosen caches, and a list of every change with Put back.

## Safe by default

- Dry run is on until you turn it off. The command needs `--run` to change anything.
- Things go to the Trash. Only caches that rebuild are deleted.
- Links are never followed, and paths are checked again just before acting.
- Keychains, keys, cloud folders and the home folder itself are always refused.
- Changes to your Mac ask for Touch ID or your password first.
- No network code, no accounts, no analytics.

## Install

Download [Endod.dmg](https://github.com/NotTesfamichael/endod/releases/latest/download/Endod.dmg). It is a universal app for Apple silicon and Intel, macOS 15 or later. Separate [Apple silicon](https://github.com/NotTesfamichael/endod/releases/latest/download/Endod-AppleSilicon.zip) and [Intel](https://github.com/NotTesfamichael/endod/releases/latest/download/Endod-Intel.zip) builds are on the releases page too.

Endod is not notarized by Apple, so macOS asks once:

1. Open the disk image and drag Endod to Applications.
2. Open Endod. macOS says it can't check it. Click **Done**.
3. Open **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.
4. Optional: turn Endod on under **Full Disk Access** to include Safari and the Trash. Because there is no paid certificate, macOS asks for this again after each new version.

## First use

Dry run is on, so nothing can be removed. Scan, look around, press Preview. When you're ready, turn off Dry run at the bottom of the window.

## The command

In the app's menu, choose **Install the endod Command…**, then type `endod` in Terminal. Nothing changes without `--run`.

```sh
endod scan                  # what can go
endod gc npm pnpm --run     # clean caches with each tool's own command
endod modules               # node_modules by project
endod apps                  # apps and their files
endod log                   # what Endod changed
endod revert 3 --run        # put something back
```

## Build from source

Needs Xcode or the Command Line Tools on macOS 15 or later. There are no third-party packages.

```sh
git clone https://github.com/NotTesfamichael/endod
cd endod
swift test
scripts/build-app.sh          # build/Endod.app, Apple silicon and Intel
scripts/make-dmg.sh           # build/Endod.dmg
```

## Contributing

Pull requests and issues are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first.

## License

[MIT](LICENSE). Made by [@NotTesfamichael](https://github.com/NotTesfamichael).
