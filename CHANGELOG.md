# FloatChat version history

## 0.5.3

- **Learn the essentials in one screen.** Quick Start shows how to switch chats, pin a conversation, stage files, and set up the global shortcut. Press **⇧⌘F** to jump into Chat Overview or replay the guide from **Settings → General → Show Quick Start**.
- **Paste screenshots and Finder files with ⌘V.** Supported sites receive the paste directly. If the page ignores it, FloatChat keeps the item on the shelf. Folders go straight to the shelf.
- **Keep attachments local until you’re ready.** Open Chat Overview and press **⌘V** to stage files or images without passing them to the website. Drag them into a chat or Finder later.
- **Keep your place.** Selected reply text survives switching tabs and opening Chat Overview. Keyboard focus returns to the chat after choosing files.
- **Find shortcuts faster.** General settings now shows your saved shortcut near the top. Press Return to add a website in Chats.

## 0.5.2

- **Collect files across chats.** Drop files and folders on the upper half of the window. Drag the stack to Finder or a supported chat, or click to preview and remove individual items. Files with the same name show their parent folders.
- **Switch from the keyboard.** Press **⇧⌘F**, move through Chat Overview with **↑** and **↓**, and press **Return** to switch or **Esc** to cancel. Instant chats appear before pins by default.
- **Keep the window compact.** The panel makes room for attachments and pinned conversations, then returns to its previous size. Turn off Dynamic Window Size in Chat Overview’s **…** menu.
- **Customize each page.** Adjust zoom in Settings, show or hide the tab strip, and reuse the latest download from Chat Overview.
- **Open FloatChat with ⌃Space.** Enable the global shortcut in Settings. Existing custom shortcuts are preserved.
- Refined ChatGPT header transparency and added native spring animations that respect Reduce Motion.

## 0.5.1

- Open Chat Overview from the toolbar to switch between pinned conversations and instant chats. Add another account for the same provider with a separate sign-in.
- Native Liquid Glass follows the window’s translucency in Settings, the chat overview, and recording controls on macOS 26 and later.
- Keep chat controls legible over translucent pages, including the sidebar and temporary-chat buttons in ChatGPT’s Chat/Work header.
- Track downloads in the menu bar and reveal completed files in Finder.

## 0.4.0

- Record your microphone and Mac playback, including audio routed through headphones. Recordings continue when you hide the window or switch chats, and supported ChatGPT composers receive the audio in the originating chat.
- Use a website’s dictation button with the same two audio sources. On supported Macs running macOS 26 or later, the floating dot expands to show optional live, on-device captions while the chat is hidden.
- Hide the chat with **⌘M** and keep the current dictation session running. The floating recording dot follows the audio level.
- Refine window translucency across the ChatGPT and Claude composer and conversation layouts.

## 0.3.4

- Keep page translucency through refreshes and conversation changes, including more ChatGPT and Claude composer layouts. Text and controls stay opaque.
- Pinned chats keep their last known title on hover. FloatChat can also recover plain-text drafts for pinned ChatGPT and Claude chats released during the current app run.
- Show an optional reply indicator for background chats. A small ring marks generating tabs, and a draggable monochrome dot reopens the most recent generating chat when the window is hidden.
- Edit built-in and custom websites, including their names, addresses, and icons. Settings adds compact hover help.
- Add a reusable local signing identity, XCTest coverage, a macOS build workflow, and tooling for signed distribution.

## 0.3.3

- Keep all eligible instant chats loaded for their inactivity period. Pins have a separate timer and reopen their saved conversation after expiry.
- Adjust translucency with a slider. The rounded panel keeps text and controls opaque through conversation changes, split panes, drawers, and inset composer backdrops.
- Switch chats with less layout work. FloatChat reuses tab buttons and applies writing-suggestion preferences when an editable field receives focus.
- Set a local image for a custom website or restore its favicon. Both READMEs now show the current panel and Settings.

## 0.3.2

- Doubao (豆包) joins the built-in chat platforms.
- Page zoom has keyboard shortcuts and a per-chat slider in Settings. Each pinned conversation can have its own zoom.
- Settings can stay open alongside the chat panel.
- The floating window can use a translucent background, reopen at its last or default position, and hide when you click away.
- Tabs highlight on hover, open a space during drag, and give haptic feedback when pinned or unpinned on supported trackpads.
- Offline, slow-load, and WebKit failures have visible recovery actions. Inactive pages are released under critical system memory pressure.

## 0.3.1

- The app and GitHub repository are now FloatChat. Existing website sign-ins, pinned links, and settings carry over.
- Keyboard input follows the selected chat when switching tabs.

## 0.3.0

- The retention timer now applies when you hide the window as well as when you switch tabs. Releasing a page keeps website sign-ins and pinned links.
- Downloads save quietly. The floating panel offers **Show in Finder** while it is visible.
- Page-load failures offer **Retry** and **Open in Browser**. Right-click any tab to see its current hostname. Cross-domain pages show the hostname in the window.
- Window size shortcuts are optional. The panel defers its shortcuts while text is being composed and recovers its position when a display is disconnected.
- Settings can edit custom websites, rename pins, and launch FloatChat at login. Use a tab’s context menu to change its website zoom, or **Check for Updates…** in the menu bar.

## 0.2.x version corrections

The original packages all reported version 0.2.0. Each corrected GitHub release has a matching version tag, DMG, ZIP, and checksum file. The original Git tags are retained as source references.

| Corrected version | Original build | Original source tag | Source commit |
| --- | --- | --- | --- |
| [0.2.1](https://github.com/elvinzhao10/FloatChat/releases/tag/v0.2.1) | 1 | `v0.2.0` | `0a972ce` |
| [0.2.2](https://github.com/elvinzhao10/FloatChat/releases/tag/v0.2.2) | 2 | `v0.2.0-build.2` | `07843fc` |
| [0.2.3](https://github.com/elvinzhao10/FloatChat/releases/tag/v0.2.3) | 3 | `v0.2.0-build.3` | `a64cf7f` |
