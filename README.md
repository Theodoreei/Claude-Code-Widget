# Claude-Code-Widget

A fun little macOS app that puts your **Claude Code** usage on your desktop and in your menu bar, starring **Clawd**, the Claude Code mascot.

<p>
  <img src="docs/images/now_m.png" width="364" alt="What Claude's Doing widget">
  <img src="docs/images/clawd.png" width="170" alt="Clawd widget">
</p>
<p>
  <img src="docs/images/today_m.png" width="364" alt="Today's Usage widget">
  <img src="docs/images/today_s.png" width="170" alt="Today's Usage small widget">
</p>
<p>
  <img src="docs/images/week_l.png" width="364" alt="Weekly Usage widget, large, with API cost shown">
  <img src="docs/images/week_m.png" width="364" alt="Weekly Usage widget, medium">
</p>

## Widgets

| Widget | Sizes | What it shows |
|---|---|---|
| **What Claude's Doing** | Small, Medium | Whether Claude is working, waiting for you or idle. It shows the current action ("Editing App.swift", "Running tests"), your latest prompt, the project, the model and how many sessions are active. |
| **Today's Usage** | Small, Medium | Tokens used today with output, sessions, tool calls and active time. The medium size adds a by-hour chart. |
| **Weekly Usage** | Small, Medium, Large | A 7-day bar chart with today highlighted and the busiest day labeled. Medium adds output, sessions and active time. Large adds a stat panel (output, sessions, active time, tool calls) and your top projects. |
| **Clawd** | Small | The mascot in a speech bubble that changes with what Claude is doing: "On it!", "Your move." or "Zzz…". |

Every widget can also show an optional **API cost equivalent** (see below).

Clawd reacts in every widget. He sleeps when Claude is idle, sparkles while it works, and pops a speech bubble when it's your turn. The menu bar app also shows a dashboard where Clawd bobs and blinks.

## Install

1. Download **ClaudeWidget.zip** from the [latest release](https://github.com/Theodoreei/Claude-Code-Widget/releases/latest) and unzip it.
2. Move **ClaudeWidget.app** to your **Applications** folder.
3. Open it. The app isn't notarized by Apple, so macOS will block it the first time:
   - Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**, or
   - run this once in Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/ClaudeWidget.app
     ```
4. A Clawd icon appears in the menu bar. Click it and tick **Launch at login**.
5. Add the widgets: right-click the desktop → **Edit Widgets** → search for **"Claude"**.

**Requirements:** macOS 14 Sonoma or later, and [Claude Code](https://claude.com/claude-code) used on the same Mac.

## How it works

Claude Code saves every session as a transcript in `~/.claude/projects/`. The menu bar app reads those files every 4 seconds. It only reads the lines added since the last pass, so it uses almost no CPU. From them it works out:

- **Token usage**: input, output, cache read and cache write tokens. Each API response is counted once.
- **Activity**: the latest tool Claude called, such as reading a file, running a command or searching, plus your latest prompt.
- **Active time**: time between Claude's responses, not counting breaks longer than 5 minutes.
- **API cost equivalent** (optional): what the same tokens would cost at Anthropic API list prices.

macOS doesn't let widgets read your home folder, so the app writes a small summary file to a shared app container and asks the widgets to redraw.

> **Keep the app running.** If it's closed, the widgets keep their last numbers and show an "Open the app to refresh" note.

### API cost equivalent

Tick **Show API cost equivalent** in the menu bar dashboard to add a dollar estimate to the widgets: a pill next to the weekly total on the large widget, and a row or cell on the smaller ones.

Each response is priced with its own model's rates (input, output, 5-minute and 1-hour cache writes, cache reads), using the [published API prices](https://platform.claude.com/docs/en/about-claude/pricing) for Claude Opus, Sonnet, Haiku, Fable and Mythos models, including the long-prompt tier for Haiku 5.5. It's an estimate:

- If you use Claude Code with a Pro or Max subscription, this isn't what you pay. It shows what the same usage would cost on the API.
- Fast mode, batch discounts and data-residency pricing aren't included.
- Responses from models that aren't in the price table count toward tokens but not toward cost.
- Prices live in `App/UsageScanner.swift` (`Pricing`). Update them there if Anthropic changes them.

Everything stays on your Mac. The app makes no network requests.

### Good to know

- **Refresh delay:** macOS limits how often widgets redraw. Status changes usually show within seconds, but token counts can lag by up to about 30 seconds.
- **Days:** "Today" starts at midnight in your time zone. "This week" is the last 7 days, including today.
- **Totals include cache reads:** most of Claude Code's tokens are cache reads (re-reading the conversation), so the big totals look large. The **output** number is what Claude actually wrote.
- **Cost is off by default:** the widgets show token counts unless you turn on the API cost equivalent.

## Build from source

You need Xcode 16 or later. [XcodeGen](https://github.com/yonaskolb/XcodeGen) is only needed if you change `project.yml`.

```bash
git clone https://github.com/Theodoreei/Claude-Code-Widget.git
cd Claude-Code-Widget
```

**Set your own Apple Developer Team ID:** change `DEVELOPMENT_TEAM` in `project.yml` (and in `ClaudeWidget.xcodeproj`, or regenerate it). The app group name is derived from the signing team automatically. To regenerate the Xcode project:

```bash
xcodegen generate
```

Build it, install it to Applications and refresh the widgets in one step:

```bash
./build-and-install.command
```

Or do it by hand:

```bash
xcodebuild -project ClaudeWidget.xcodeproj -scheme ClaudeWidget -configuration Release -derivedDataPath build build
ditto build/Build/Products/Release/ClaudeWidget.app /Applications/ClaudeWidget.app
```

You can also open `ClaudeWidget.xcodeproj` in Xcode and press Run.

**Previewing layout changes:** `Scripts/build.sh preview` renders every widget, at real widget sizes, to PNGs in `previews/` without installing anything. It also writes the README screenshots to `previews/docs/`.

### Project layout

```
App/        Menu bar app: transcript scanner, dashboard, launch at login
Widgets/    WidgetKit extension: the four widgets
Shared/     Code used by both: snapshot model, formatting, Clawd drawing
Scripts/    build.sh (build, install, render previews), RenderPreviews.swift, make_icon.swift
project.yml XcodeGen spec for ClaudeWidget.xcodeproj
```

## Troubleshooting

- **Widgets don't show up in the gallery:** make sure the app is in `/Applications` and has been opened at least once. Then log out and back in.
- **The widgets say "Open the app to refresh":** the menu bar app isn't running. Open it, and tick **Launch at login**.
- **Everything shows zero:** check that `~/.claude/projects/` exists and has `.jsonl` files from the last week.

## Credits

Clawd and Claude Code belong to [Anthropic](https://www.anthropic.com). This is an unofficial fan project and isn't affiliated with or endorsed by Anthropic.
