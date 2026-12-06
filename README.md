<div align="center">
  <img src="Resources/AppIcon-FloatChat-1024.png" width="104" alt="FloatChat app icon">
  <h1>FloatChat</h1>
  <p><strong>Your chat websites in one floating Mac window.</strong></p>
  <p><a href="https://github.com/elvinzhao10/FloatChat/releases/latest"><strong>Download for Mac</strong></a> · <a href="README.zh-CN.md">简体中文</a> · <a href="CHANGELOG.md">What’s new</a></p>
  <p>macOS 14+ · Apple silicon and Intel</p>
  <p>FloatChat packs the chat websites you already use into a small, native macOS window. It uses Swift, AppKit, and the WebKit browser engine built into macOS. Pages are released when they’re idle, and there’s no separate browser runtime to ship.</p>
  <p>Sign in directly on each website. WebKit keeps FloatChat’s sessions locally, separately from your default browser. FloatChat needs no account or API key of its own. Keep it alongside your other Mac apps, or open the current page in your default browser anytime.</p>
  <p><img src="docs/images/panel.png" width="350" alt="FloatChat’s rounded panel with all nine provider icons and the ChatGPT composer"></p>
  <p><img src="Resources/Providers/chatgpt.png" width="24" height="24" alt="ChatGPT"> <img src="Resources/Providers/claude.png" width="24" height="24" alt="Claude"> <img src="Resources/Providers/deepseek.png" width="24" height="24" alt="DeepSeek"> <img src="Resources/Providers/kimi.png" width="24" height="24" alt="Kimi"> <img src="Resources/Providers/gemini.png" width="24" height="24" alt="Gemini"> <img src="Resources/Providers/perplexity.png" width="24" height="24" alt="Perplexity"> <img src="Resources/Providers/copilot.png" width="24" height="24" alt="Copilot"> <img src="Resources/Providers/grok.png" width="24" height="24" alt="Grok"> <img src="Resources/Providers/doubao.png" width="24" height="24" alt=""></p>
  <p>Nine built-in providers, plus any HTTPS chat website you add.</p>
</div>

## Get started

1. Download the **DMG**, open it, and drag **FloatChat** into **Applications**. The ZIP contains the same app.
2. Open FloatChat from **Applications**. Use its menu bar icon to reopen the window, or enable the global shortcut in **Settings → General** for **⌥Space** access.
3. Pick a provider icon and sign in on its website with your existing account. FloatChat works without API keys.

<details>
<summary>If macOS blocks the first launch</summary>

For ad-hoc-signed builds such as 0.4.0, macOS may require a first-launch approval. After trying to open it, verify the download came from the official release page, then choose **System Settings → Privacy & Security → Open Anyway**. [Apple’s first-launch guide](https://support.apple.com/en-us/102445)

</details>

## Use the floating window

| To… | Do this |
| --- | --- |
| Switch chats | Click a provider icon or press **⌘1–9**. Click the **Chat Overview** icon or press **⇧⌘F** to browse pinned conversations and instant chats in a popover above the current chat. Press **⌃Tab** or **⌃⇧Tab** to cycle through visible tabs, including pins. Right-click any tab and choose **Switch Chat** to find a pin by topic and account. |
| Use a second account | Right-click a tab and choose **Add Another Account**. Sign in on the new tab. Its pins retain that login. |
| Keep a conversation | Click the pin to save its link. Instant chats and pins share the same strip. Pinned tabs have a small pin badge. Hover a pin for its account and topic. Right-click it to rename or close it. |
| Adjust page size | Press **⌘+**, **⌘−**, or **⌘0** to reset. Use the percentage next to any chat in **Settings → Chats** for a slider. Each pinned chat can have its own zoom. |
| Move or resize | Drag the top edge to move, drag the corner to resize, or double-click the header to expand and restore. |
| Continue in your browser | Choose **Open in Browser** in the toolbar to open the current page in your default browser. Use it when a provider requires a browser for sign-in or uploads. |
| Attach or download a file | Use the site’s upload button, paste, or drag a file in where supported. Completed downloads go to Downloads. Choose **Downloads** from the Float Chat menu bar icon to see progress or select a recent file to reveal it in Finder. |

## Record audio or dictate

| To… | Do this |
| --- | --- |
| Attach audio for notes or a transcript | Choose **Record and Attach Audio** in FloatChat. Capture continues when you hide the window or switch chats. Stop from the toolbar or the red dot. Supported ChatGPT chats receive the M4A in the original composer for you to review and send. |
| Turn speech into editable text | Enable **Website Dictation** in **Settings → General → Recordings**. Click the website’s microphone and approve **Share Mac Audio**. Finish in the website so it can return the text to its composer. |
| See live words while the chat is hidden | Enable **Preview dictation when hidden**. Start website dictation, hide FloatChat with **⌘M**, and click the red dot to expand it. Live captions use Apple’s on-device speech model on supported Macs running macOS 26 or later. The first use may download a model for your selected app language. |

<p align="center"><img src="docs/images/dictation-captions.png" width="278" alt="FloatChat’s floating recording dot expanded to show a live caption"></p>

On macOS 14.2 or later, recording and website dictation can include your microphone and Mac playback, including through headphones. macOS may ask you to allow system audio capture. Temporary audio attachments expire after an hour. Turn on **Keep a copy in Downloads** to save a separate file. FloatChat’s live captions stay on your Mac. Website dictation shares the approved audio with the chat site.

## Add your own chat platform

1. Click the sliders icon to open **Settings → Chats**.
2. Enter a name and the platform’s HTTPS address, such as `https://chat.example.com`, then click **＋**.
3. Click the new icon in the floating window and sign in on the website.

<p align="center"><img src="docs/images/websites.png" width="460" alt="Chats settings with website name, address and add button at the bottom"></p>

Settings can stay open beside the floating window. In **Chats**, drag to reorder, hide sites with their switches, click the pencil to change a built-in or custom site’s name or address, or rename a pin. Click a website’s icon to choose a local image, restore the site’s icon, or refresh it. Right-click a tab to check its hostname or change its zoom. In **General → Floating Window**, choose the last or default position, hide the window on outside clicks, or adjust **Translucency** with a slider. The slider reveals blurred glass behind page backgrounds. Text, icons, and embedded media keep their original opacity. macOS 26 and later use Liquid Glass.

<p align="center"><img src="docs/images/general.png" width="460" alt="General settings with the Translucency slider and separate retention timers for instant and pinned chats"></p>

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
