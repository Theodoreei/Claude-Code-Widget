#!/bin/bash
# Leave this running while Claude works on the widgets. It does one thing: when a
# .claude-request file appears in this folder, it runs Scripts/build.sh (preview or install)
# and writes .claude-done. Close the window or press Ctrl-C to stop.
cd "$(dirname "$0")"
echo "Watching $PWD for build requests. Ctrl-C to stop."
while true; do
  if [ -f .claude-request ]; then
    MODE=$(head -c 16 .claude-request | tr -cd 'a-z'); rm -f .claude-request
    [ "$MODE" = "install" ] || MODE=preview
    echo "$(date +%T)  building ($MODE)…"
    rm -f build/render-previews
    bash Scripts/build.sh "$MODE"
    date > .claude-done
    echo "$(date +%T)  done: $(grep -E 'INSTALLED|FAILED|previews written|error' build.log | head -3 | tr '\n' ' ')"
  fi
  sleep 2
done
