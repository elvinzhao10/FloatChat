<div align="center">
  <img src="Resources/AppIcon-FloatChat-1024.png" width="104" alt="FloatChat app icon">
  <h1>FloatChat</h1>
  <p><strong>Your chat websites in one floating Mac window.</strong></p>
  <p><a href="https://github.com/elvinzhao10/FloatChat/releases/latest"><strong>Download for Mac</strong></a> · <a href="README.zh-CN.md">简体中文</a> · <a href="CHANGELOG.md">What’s new</a></p>
  <p>macOS 14+ · Apple silicon and Intel</p>
  <p>FloatChat packs the chat websites you already use into a small, native macOS window. It uses Swift, AppKit, and the WebKit browser engine built into macOS. Pages are released when they’re idle, and there’s no separate browser runtime to ship.</p>
  <p>Sign in directly on each website. WebKit keeps FloatChat’s sessions locally, separately from your default browser. FloatChat needs no account or API key of its own. Keep it alongside your other Mac apps, or open the current page in your default browser anytime.</p>
  <p><img src="docs/images/panel.png" width="350" alt="FloatChat’s quick-switch tabs and ChatGPT composer"></p>
  <p><img src="Resources/Providers/chatgpt.png" width="24" height="24" alt="ChatGPT"> <img src="Resources/Providers/claude.png" width="24" height="24" alt="Claude"> <img src="Resources/Providers/deepseek.png" width="24" height="24" alt="DeepSeek"> <img src="Resources/Providers/kimi.png" width="24" height="24" alt="Kimi"> <img src="Resources/Providers/gemini.png" width="24" height="24" alt="Gemini"> <img src="Resources/Providers/perplexity.png" width="24" height="24" alt="Perplexity"> <img src="Resources/Providers/copilot.png" width="24" height="24" alt="Copilot"> <img src="Resources/Providers/grok.png" width="24" height="24" alt="Grok"> <img src="Resources/Providers/doubao.png" width="24" height="24" alt=""></p>
  <p>Nine built-in providers, plus any HTTPS chat website you add.</p>
</div>

## Get started

1. Download the **DMG**, open it, and drag **FloatChat** into **Applications**. The ZIP contains the same app.
2. Open FloatChat from **Applications**. Use its menu bar icon to reopen the window, or enable the global shortcut in **Settings → General** for **⌃Space** access.
3. Click a provider icon and sign in on its website with your existing account. FloatChat works without API keys.

Replay the guide anytime in **Settings → General → Show Quick Start**. Choose **Shortcut Settings** in the guide to see your current shortcut and turn it on.

<p align="center"><img src="docs/images/quick-start.png" width="320" alt="FloatChat Quick Start guide"></p>

<details>
<summary>If macOS blocks the first launch</summary>

For ad-hoc-signed builds, macOS may require a first-launch approval. After trying to open it, verify the download came from the official release page, then choose **System Settings → Privacy & Security → Open Anyway**. [Apple’s first-launch guide](https://support.apple.com/en-us/102445)

</details>

## Use the floating window

| To… | Do this |
| --- | --- |
| Switch chats | Click an icon or open Chat Overview with **⇧⌘F**. Move with **↑** and **↓**, then press **Return** to switch or **Esc** to cancel. Use **⌃Tab**, **⌃⇧Tab**, or **⌘1–9** for quick switching. Choose **… → Show Tab Strip** in Chat Overview to toggle the draggable icons. |
| Manage chats | Right-click a row in Chat Overview to copy a page link, adjust zoom, or add an account. Use **…** to reset the window size or expand and restore it. |
| Keep a conversation | Click the pin to save the current conversation. Right-click a pin in Chat Overview to rename or close it. |
| Adjust page size | Press **⌘+**, **⌘−**, or **⌘0** to reset. Use the slider next to each chat in **Settings → Chats**. Each pinned chat can have its own zoom. |
| Move or resize | Drag the top edge to move, drag the corner to resize, or double-click the header to expand and restore. |
| Continue in your browser | Choose **Open in Browser** in the toolbar to open the current page in your default browser. Use it when a provider requires a browser for sign-in or uploads. |
| Attach or download a file | Use the site’s upload button, paste, or drag a file in where supported. Completed downloads go to Downloads. Choose **Downloads** from the Float Chat menu bar icon to see progress or select a recent file to reveal it in Finder. |

The window grows temporarily for files and for pinned chats at the default size. Drag the corner to choose your own height, or turn off **Chat Overview → … → Dynamic Window Size**.

## Move files between chats

Press **⌘V** in a chat to paste a screenshot or Finder file. If the page ignores the paste, FloatChat keeps the item on the shelf. Folders go straight to the shelf. To keep an item local from the start, open **Chat Overview** and press **⌘V** or choose **… → Paste to Shelf**. Drag it into the chat when ready.

Drag files or folders over the **upper half of a chat** and release when the shelf symbol appears. Drop near the composer in the lower half for direct website uploads.

- Drag the stack into a supported chat or a Finder folder to copy all the files together.
- Click the stack to drag one item, preview it with Quick Look, or remove it. Items with the same name show their parent folders. A single file opens directly in Quick Look.
- Right-click the stack to copy all files or reveal them in Finder. When macOS spring loading is enabled, pause over a chat icon during a file drag to switch chats.

Choose **… → Stage Last Download** in Chat Overview to reuse a recent download.

Each folder stays together as one item. The shelf does not scan or expand folders. Direct folder uploads depend on the website.

Items stay on the shelf across chat switches until you remove them or quit. Staging keeps local references. The website receives a file only when you attach it. Clearing the shelf leaves the originals in place.

<p align="center"><img src="docs/images/overview.png" width="275" alt="Chat Overview showing a sample pin and instant chats"> <img src="docs/images/drop.png" width="275" alt="Drop hint in the upper half of a chat"> <img src="docs/images/shelf.png" width="275" alt="Shelf with a folder and two documents above the chat"></p>

## Record audio or dictate

| To… | Do this |
| --- | --- |
| Attach audio for notes or a transcript | Choose **Record and Attach Audio** in FloatChat. Capture continues when you hide the window or switch chats. Stop from the toolbar or the red dot. Supported ChatGPT chats receive the M4A in the original composer for you to review and send. |
| Turn speech into editable text | Enable **Website Dictation** in **Settings → General → Recordings**. Click the website’s microphone and approve **Share Mac Audio**. Finish in the website so it can return the text to its composer. |
| See live words while the chat is hidden | Enable **Preview dictation when hidden**. Start website dictation, hide FloatChat with **⌘M**, and click the red dot to expand it. Live captions use Apple’s on-device speech model on supported Macs running macOS 26 or later. The first use may download a model for your selected app language. |

<p align="center"><img src="docs/images/dictation-captions.png" width="278" alt="FloatChat’s floating recording dot expanded to show a live caption"></p>

On macOS 14.2 or later, recording and website dictation can include your microphone and Mac playback, including through headphones. macOS may ask you to allow system audio capture. Temporary audio attachments expire after an hour. Turn on **Keep a copy in Downloads** to save a separate file. FloatChat’s live captions stay on your Mac. Website dictation shares the approved audio with the chat site.

## Add your own chat platform

1. Click the gear or press **⌘,** and select **Chats**.
2. Enter a name and the platform’s HTTPS address, such as `https://chat.example.com`, then click **＋**.
3. Click the new icon in the floating window and sign in on the website.

<p align="center"><img src="docs/images/websites.png" width="460" alt="Chats settings with website name, address and add button at the bottom"></p>

Settings can stay open beside the floating window. In **Chats**, drag to reorder, hide sites with their switches, click the pencil to change a built-in or custom site’s name or address, or rename a pin. Click a website’s icon to choose a local image, restore the site’s icon, or refresh it. Right-click a tab to check its hostname or change its zoom. In **General → Floating Window**, keep the last position or center the window on the display under the pointer, hide the window on outside clicks, or adjust **Translucency** with a slider. Click the percentage to reset translucency to 40%. The slider reveals blurred glass behind page backgrounds. Text, icons, and embedded media keep their original opacity. macOS 26 and later use Liquid Glass.

<p align="center"><img src="docs/images/general.png" width="460" alt="Quick Start, shortcut controls and floating window preferences"></p>

## Page retention and sign-ins

FloatChat keeps live pages while they are inactive. Under **Settings → General → Keep inactive chats**, choose a duration for instant chats and another for pins. The timer starts when you leave a chat or hide the window. After expiry, an instant chat reopens at its starting page and a pin reopens its saved conversation. Sign-ins are kept. FloatChat can recover unsent plain text in a pinned ChatGPT or Claude conversation during the current app run. Attachments and formatting can be lost when a page is released.

Turn on **Settings → General → Show reply indicator** to see a small ring on tabs generating a reply in the background. When the window is hidden, a movable dot reopens the most recent generating chat. Detection depends on the website’s stop button. Hover over **?** in Settings for more detail.

FloatChat and your default browser maintain separate sign-in sessions. Hiding or removing a website keeps its local login. Custom icons are fetched directly from the website over HTTPS in a separate session without chat cookies.

<details>
<summary>Clear website data or uninstall</summary>

Before uninstalling, choose **Settings → General → Privacy → Clear All Website Sign-ins…** and wait for it to finish. This clears local website storage in FloatChat. If you’ve already moved FloatChat to Trash, reinstall it from the official release page, run the clear action, then quit and remove it again.

For manual cleanup, quit FloatChat. In Finder, press **⇧⌘G** and check `~/Library/WebKit`, `~/Library/HTTPStorages`, and `~/Library/Caches`. Move only the folder named `dev.quickchat.omni` to Trash in each location if present. Storage locations vary with macOS version. The in-app reset is the reliable way to clear every FloatChat sign-in.

</details>

## Project

[Release history](https://github.com/elvinzhao10/FloatChat/releases) · [Changelog](CHANGELOG.md) · [Security](SECURITY.md) · [Release checks](docs/RELEASE-AUDIT.md) · [MIT license](LICENSE)

<details>
<summary>Build from source</summary>

With Apple’s macOS 26 SDK or later installed, run `make app`. The bundle is built at `build/FloatChat.app`. See the [build and release guide](docs/releases.md) for tests, automatic updates, and distribution.

</details>

Based on [shuaibird/Quick-Chat](https://github.com/shuaibird/Quick-Chat). Provider names and logos belong to their respective owners.
