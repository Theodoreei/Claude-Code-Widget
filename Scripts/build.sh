#!/bin/bash
# Usage: Scripts/build.sh [preview|install]
#   preview  render every widget to previews/*.png (fast, changes nothing on the Mac)
#   install  build the app, replace /Applications/ClaudeWidget.app, refresh widgets, then render previews
cd "$(dirname "$0")/.."
MODE="${1:-install}"
LOG="$PWD/build.log"; FULL="$PWD/build-full.log"
{
  echo "== $(date)  mode=$MODE"
  if [ "$MODE" = "install" ]; then
    xcodebuild -project ClaudeWidget.xcodeproj -scheme ClaudeWidget -configuration Release \
      -derivedDataPath build -allowProvisioningUpdates build > "$FULL" 2>&1
    grep -E 'error:|BUILD (SUCCEEDED|FAILED)' "$FULL" | head -60
    if grep -q 'BUILD SUCCEEDED' "$FULL"; then
      pkill -x ClaudeWidget; sleep 1
      rm -rf /Applications/ClaudeWidget.app
      ditto build/Build/Products/Release/ClaudeWidget.app /Applications/ClaudeWidget.app
      rm -rf build/Build/Products
      LSR=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
      "$LSR" -f -R -trusted /Applications/ClaudeWidget.app
      killall chronod NotificationCenter 2>/dev/null
      open /Applications/ClaudeWidget.app
      echo "== INSTALLED"
    else
      echo "== BUILD FAILED"
    fi
  fi
  echo "== rendering previews"
  mkdir -p build previews
  xcrun -sdk macosx swiftc -parse-as-library -D RENDER_PREVIEWS -target arm64-apple-macos14.0 \
    Shared/Snapshot.swift Shared/Clawd.swift Widgets/Widgets.swift Scripts/RenderPreviews.swift \
    -o build/render-previews 2>&1 | grep -E 'error' | head -40
  [ -x build/render-previews ] && build/render-previews previews
  echo "== END"
} > "$LOG" 2>&1
