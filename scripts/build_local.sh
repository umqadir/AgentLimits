#!/bin/zsh
# Build, sign with the local Apple Development identity (no provisioning profile), and install to /Applications.
# Team-prefixed App Group entitlements need no profile on macOS, so the build never expires.
set -euo pipefail
cd "${0:A:h}/.."

TEAM=7SRSHFPZGD
GROUP="$TEAM.com.umqadir.agentlimits"
IDENTITY="${SIGN_IDENTITY:-Apple Development: uzairq93@gmail.com (LZYW8SZDF9)}"
DD="${DERIVED_DATA:-$PWD/build/DerivedData}"
APP="$DD/Build/Products/Release/AgentLimits.app"
ENT="$PWD/build/entitlements"

if [[ "${1:-}" != "--sign-only" ]]; then
  xcodebuild -scheme AgentLimits -configuration Release -destination 'platform=macOS' \
    -derivedDataPath "$DD" CODE_SIGNING_ALLOWED=NO build -quiet
fi

mkdir -p "$ENT"
cat > "$ENT/app.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.security.application-groups</key><array><string>$GROUP</string></array>
</dict></plist>
EOF
cat > "$ENT/widget.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.security.app-sandbox</key><true/>
<key>com.apple.security.application-groups</key><array><string>$GROUP</string></array>
</dict></plist>
EOF

sign() { codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$@"; }

# Inside-out: Sparkle internals, frameworks, widget, then the app.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
if [[ -d "$SPARKLE" ]]; then
  for x in "$SPARKLE"/Versions/B/XPCServices/*.xpc "$SPARKLE"/Versions/B/Autoupdate "$SPARKLE"/Versions/B/Updater.app; do
    [[ -e "$x" ]] && sign "$x"
  done
fi
for f in "$APP"/Contents/Frameworks/*(N); do sign "$f"; done
sign --entitlements "$ENT/widget.plist" "$APP/Contents/PlugIns/AgentLimitsWidgetExtension.appex"
sign --entitlements "$ENT/app.plist" "$APP"
codesign --verify --deep --strict "$APP"

osascript -e 'quit app id "com.umqadir.agentlimits"' 2>/dev/null || true
sleep 1
rm -rf /Applications/AgentLimits.app
ditto "$APP" /Applications/AgentLimits.app
LSR=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSR" -f -R /Applications/AgentLimits.app
pluginkit -a /Applications/AgentLimits.app/Contents/PlugIns/AgentLimitsWidgetExtension.appex
open -g /Applications/AgentLimits.app
echo "Installed /Applications/AgentLimits.app"
