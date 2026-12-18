#!/bin/zsh
# Builds build/Endod.app for Apple silicon and Intel, signed on this Mac without a certificate.
# Use --fast to build only for this Mac.
set -e
cd "${0:A:h}/.."
version=1.0.0
flags=(-c release)
# With only the Command Line Tools (no Xcode), the newest SDK can lack SwiftUI's macro plugin.
# Then build against the newest macOS 26 SDK that came with them, if there is one.
if [[ -z $SDKROOT && $(xcode-select -p) == */CommandLineTools ]]; then
  sdks=$(xcode-select -p)/SDKs
  older=(${sdks}/MacOSX26.*.sdk(N))
  [[ -n $older && ! -d $(xcode-select -p)/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib && ! -f $(xcode-select -p)/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib ]] && export SDKROOT=${older[-1]}
fi
[[ $1 == --fast ]] || flags+=(--arch arm64 --arch x86_64)
swift build $flags
bin=$(swift build $flags --show-bin-path)
app=build/Endod.app
/bin/rm -rf $app
/bin/mkdir -p $app/Contents/{MacOS,Helpers,Resources}
/bin/cp $bin/EndodApp $app/Contents/MacOS/Endod
/bin/cp $bin/endod $app/Contents/Helpers/endod
if [[ ! -f build/Endod.icns || scripts/icon.swift -nt build/Endod.icns ]]; then
  swift scripts/icon.swift build/Endod.iconset
  iconutil -c icns build/Endod.iconset -o build/Endod.icns
fi
/bin/cp build/Endod.icns $app/Contents/Resources/
cat > $app/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>app.endod.Endod</string>
<key>CFBundleName</key><string>Endod</string>
<key>CFBundleExecutable</key><string>Endod</string>
<key>CFBundleIconFile</key><string>Endod</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSHumanReadableCopyright</key><string>Made by @NotTesfamichael. github.com/NotTesfamichael/endod</string>
<key>NSDesktopFolderUsageDescription</key><string>Endod measures what fills your disk. It only reads until you choose something to remove.</string>
<key>NSDocumentsFolderUsageDescription</key><string>Endod measures what fills your disk. It only reads until you choose something to remove.</string>
<key>NSDownloadsFolderUsageDescription</key><string>Endod measures what fills your disk and finds old downloads. It only reads until you choose something to remove.</string>
</dict></plist>
PLIST
codesign --force --options runtime --sign - $app/Contents/Helpers/endod
codesign --force --options runtime --sign - $app
codesign --verify --deep --strict $app
echo "Built $app ($(du -sh $app | cut -f1 | xargs))"
