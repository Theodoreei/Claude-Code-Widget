#!/bin/bash
# Build Claude Widget from this folder, replace /Applications/ClaudeWidget.app and refresh the widgets.
exec bash "$(dirname "$0")/Scripts/build.sh" install
