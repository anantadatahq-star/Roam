#!/bin/bash
# Regenerate the Xcode project from project.yml.
# Uses XcodeGen 2.41 (pinned in tools/) because newer versions (2.42+)
# generate file system synchronized groups that crash Xcode 15.4.
set -e

cd "$(dirname "$0")/../.."

rm -rf Roam.xcodeproj
./tools/xcodegen generate

# Restore Info.plist permissions (XcodeGen overwrites these)
cat > Roam/Info.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>$(DEVELOPMENT_LANGUAGE)</string>
	<key>CFBundleExecutable</key>
	<string>$(EXECUTABLE_NAME)</string>
	<key>CFBundleIdentifier</key>
	<string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>$(PRODUCT_NAME)</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.0</string>
	<key>CFBundleVersion</key>
	<string>1</string>
	<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
	<string>Roam uses your location to clear fog on the map as you walk and run. Enable "Always" to track your walks even when the app is in the background.</string>
	<key>NSLocationWhenInUseUsageDescription</key>
	<string>Roam uses your location to clear fog on the map as you walk and run.</string>
	<key>NSMotionUsageDescription</key>
	<string>Roam detects walking and running to automatically track your exploration.</string>
	<key>UIBackgroundModes</key>
	<array>
		<string>location</string>
	</array>
</dict>
</plist>
EOF

echo "Xcode project regenerated successfully with XcodeGen 2.41."
