#!/bin/bash
# Builds Claude Widget from this folder, replaces /Applications/ClaudeWidget.app, and relaunches it.
cd "$(dirname "$0")"
LOG="$PWD/build.log"; FULL="$PWD/build-full.log"
{
  echo "== $(date)"
  echo "== signing identities:"; security find-identity -v -p codesigning
  xcodebuild -project ClaudeWidget.xcodeproj -scheme ClaudeWidget -configuration Release \
    -derivedDataPath build -allowProvisioningUpdates build > "$FULL" 2>&1
  grep -E 'error:|BUILD (SUCCEEDED|FAILED)' "$FULL" | head -60
  if grep -q 'BUILD SUCCEEDED' "$FULL"; then
    echo "== installing"
    pkill -x ClaudeWidget; sleep 1
    rm -rf /Applications/ClaudeWidget.app
    ditto build/Build/Products/Release/ClaudeWidget.app /Applications/ClaudeWidget.app
    codesign -dv --entitlements - /Applications/ClaudeWidget.app 2>&1 | grep -E 'TeamIdentifier|Authority=Apple|ClaudeWidget</string>'
    # Keep only the installed copy registered, then make macOS reload the widget extension.
    LSR=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    rm -rf build/Build/Products
    "$LSR" -f -R -trusted /Applications/ClaudeWidget.app
    killall chronod NotificationCenter 2>/dev/null
    open /Applications/ClaudeWidget.app
    echo "== DONE"
  else
    echo "== BUILD FAILED"
  fi
} > "$LOG" 2>&1
echo "Finished. Details in build.log"
