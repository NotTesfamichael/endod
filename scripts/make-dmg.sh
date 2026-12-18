#!/bin/zsh
# Builds build/Endod.dmg: a window with Endod, an arrow and Applications, to drag and drop.
# Run scripts/build-app.sh first. Finder lays the window out, so macOS may ask once
# to let Terminal control Finder.
set -e
cd "${0:A:h}/.."
app=build/Endod.app
[[ -d $app ]] || { echo "Run scripts/build-app.sh first."; exit 1; }
version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" $app/Contents/Info.plist)
name="Endod $version"
stage=build/dmg rw=build/Endod-rw.dmg
/bin/rm -rf $stage $rw build/Endod.dmg
/bin/mkdir -p $stage/.background
/bin/cp -R $app $stage/
/bin/ln -s /Applications $stage/Applications
swift scripts/dmg-background.swift $stage/.background
tiffutil -cathidpicheck $stage/.background/background.png $stage/.background/background@2x.png -out $stage/.background/background.tiff >/dev/null
/bin/rm $stage/.background/*.png

# A writable image first, so Finder can save the window layout into it.
# A copy left open by an earlier run would block this one.
for v in /Volumes/"$name"*(N); do hdiutil detach -quiet -force "$v" || true; done
hdiutil create -volname "$name" -srcfolder $stage -fs HFS+ -format UDRW -ov $rw >/dev/null
/bin/rm -rf $stage
mount=$(hdiutil attach -readwrite -noverify -noautoopen $rw | grep -o "/Volumes/.*$")
osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$name"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    try
      set pathbar visible of container window to false
    end try
    set the bounds of container window to {200, 120, 840, 628}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "Endod.app" of container window to {170, 186}
    set position of item "Applications" of container window to {470, 186}
    close
    open
    set the bounds of container window to {200, 120, 840, 628}
    update without registering applications
    delay 3
    close
  end tell
end tell
APPLESCRIPT
# Finder writes the layout a moment later.
for i in {1..20}; do [[ -f "$mount/.DS_Store" ]] && break; sleep 0.5; done
sleep 1
# The volume icon goes in last: Finder drops it while laying out the window.
/bin/cp build/Endod.icns "$mount/.VolumeIcon.icns"
SetFile -a C "$mount" 2>/dev/null || true
# Finder opens the window by itself when the disk image is opened.
bless --folder "$mount" --openfolder "$mount" 2>/dev/null || true
sync
hdiutil detach -quiet "$mount" || { sleep 2; hdiutil detach -quiet -force "$mount"; }
hdiutil convert $rw -format UDZO -imagekey zlib-level=9 -o build/Endod.dmg >/dev/null
/bin/rm -f $rw
# The file itself shows the Endod icon in Finder too.
swift - build/Endod.icns build/Endod.dmg <<'SWIFT'
import AppKit
let a = CommandLine.arguments
guard let icon = NSImage(contentsOfFile: a[1]), NSWorkspace.shared.setIcon(icon, forFile: a[2]) else { print("Could not set the file icon."); exit(1) }
SWIFT
echo "Built build/Endod.dmg ($(du -h build/Endod.dmg | cut -f1 | xargs))"
