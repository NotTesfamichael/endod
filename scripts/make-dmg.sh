#!/bin/zsh
# Builds build/Endod.dmg: Endod.app next to an Applications link, to drag and drop.
# Run scripts/build-app.sh first.
set -e
cd "${0:A:h}/.."
app=build/Endod.app
[[ -d $app ]] || { echo "Run scripts/build-app.sh first."; exit 1; }
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" $app/Contents/Info.plist)
stage=build/dmg
/bin/rm -rf $stage build/Endod.dmg
/bin/mkdir -p $stage
/bin/cp -R $app $stage/
/bin/ln -s /Applications $stage/Applications
cat > "$stage/Read me first.txt" <<TXT
Endod $version

1. Drag Endod onto Applications.
2. Endod isn't signed by Apple yet, so the first time:
   open Applications, Control-click Endod and choose Open, then Open again.
   If macOS still refuses, open System Settings > Privacy & Security
   and click Open Anyway next to Endod.
3. Dry run is on at first: Endod only shows what it would do.
   Turn it off at the bottom of the window when you want to clean for real.

Needs macOS 15 or later. Works on Apple silicon and Intel.
TXT
hdiutil create -volname "Endod" -srcfolder $stage -fs HFS+ -format UDZO -ov build/Endod.dmg >/dev/null
/bin/rm -rf $stage
echo "Built build/Endod.dmg ($(du -h build/Endod.dmg | cut -f1 | xargs))"
