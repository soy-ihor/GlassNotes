# Glass Notes

**English** · [Українська](README.uk.md)

<img src="docs/icon.png" width="96" align="right" alt="Glass Notes icon">

Tiny macOS notes for the menu bar and the desktop. Write a note or a checklist in a Liquid Glass panel under the menu bar icon, and keep it on your desktop as a widget, without the big header the built-in Reminders widget has.

- **Menu bar panel.** Click the icon and the note you used last opens. Swipe left or right with two fingers, use ‹ ›, or click the dots to switch notes.
- **Checklists.** Start a line with `- ` (or press ⇧⌘L) and it gets a circle. Click the circle to mark it done.
- **Desktop widgets** in every size. Each of **Glass Notes 1, 2 and 3** shows its own note, and ‹ › on the widget picks which one.
- **Per note:** header color and text size (A− / A+ at the bottom of the panel).
- **Header on or off.** Hide the title to give the whole widget to your text.
- **All notes** list: open, reorder by dragging, delete. Deleted notes stay in **Recently Deleted** for 7 days.
- **Lightweight.** Native Swift, no dependencies, about 13 MB of memory and 0% CPU when idle.

Requires macOS 26 or later on Apple Silicon.

## Install

Download `GlassNotes.zip` from [Releases](../../releases), unzip it and move `GlassNotes.app` to Applications.

The app is not notarized by Apple, so macOS blocks it on first launch. Open **System Settings → Privacy & Security** and click **Open Anyway**, or run:

```bash
xattr -dr com.apple.quarantine /Applications/GlassNotes.app
```

Then right-click the desktop → **Edit Widgets**, search for **Glass Notes** and drag a widget out.

## Usage

| Action | Result |
|---|---|
| Click the menu bar icon or a widget | Open / close the panel |
| Two-finger swipe, ‹ ›, ⌘[ ⌘] | Previous / next note |
| `- ` at the start of a line, or ⇧⌘L | Checklist item |
| Click a circle | Mark done / not done |
| ↩ on an item / ↩ on an empty item | New item / end the list |
| A− A+, ⌘− ⌘+ | Text size of this note |
| Color dots | Header color of this note |
| ☰ | All notes and Recently Deleted |
| + or ⌘N | New note |
| ⋯ | Show on widget, header on/off, delete, launch at login |
| Esc or click outside | Close the panel |

## How it works

Notes live in `~/Library/Application Support/GlassNotes/notes.json`. The widget extension is sandboxed and reads that file through a read-only sandbox exception, so no App Group (and no paid developer account) is needed. ‹ › on a widget are links back to the app (`glassnotes://next?slot=1`), which updates the file and reloads the widgets.

Each widget instance can't have its own settings without App Intents metadata, which only Xcode generates. So the app ships three widget kinds, and each remembers its own note.

The panel is a non-activating `NSPanel` with SwiftUI and `glassEffect`. The editor is an `NSTextView` that hides the `- ` / `+ ` markers and draws the circles in their place, so the file stays plain text. The app icon is drawn by `Tools/make-icon.swift` during the build.

## Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`), not full Xcode.

```bash
bash build.sh            # build/GlassNotes.app
bash build.sh install    # build, copy to /Applications and launch
bash build.sh dist       # build/GlassNotes.zip to share
```

## Why isn't it notarized?

Notarization needs a paid Apple Developer account, and Glass Notes is a free hobby project, so the release is only ad-hoc signed. If you'd rather not trust a downloaded binary, read the code (about 1,200 lines of Swift, no dependencies) and build it yourself: an app you build on your own Mac opens without any warning. The SHA-256 of the release zip is in the release notes.

## License

[MIT](LICENSE)
