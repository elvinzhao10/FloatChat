# FloatChat release checks

## 0.5.3 (build 76)

- Ran `FLOATCHAT_TEST_EDIT_KEYS=1 make check` on Apple silicon. Local WebKit fixtures received a generated image and a Finder file, handled ignored pastes through the shelf, and preserved selected text across tab switches. No live uploads were tested.
- Verified first-launch presentation, shortcut setup, replay from General, Escape dismissal and opening Chat Overview with ⇧⌘F. Reviewed screenshots of the guide and General settings.
- Verified both SHA-256 checksums, extracted the ZIP and mounted the DMG read-only. Both signatures passed verification, the executables matched and the Applications shortcut pointed to /Applications. Both slices target macOS 14. Intel execution was not tested.
- Community packages use ad-hoc signing without Apple notarization or Sparkle.

## 0.5.2 (build 73)

- The universal community build is ad-hoc signed without Apple notarization or Sparkle. Both Mach-O slices target macOS 14. Tests ran on Apple silicon. Intel execution was not tested.
- `make check` passed, including website audio, click delivery through Chat Overview, keyboard selection and restoration, folder and multi-file pasteboard round trips, individual removal, and compact window sizing. The live WebKit panel test used a signed-out ChatGPT session. Website upload support varies.
- Verified the ZIP extraction and code signature, DMG integrity, Applications shortcut, and both SHA-256 checksums. The executable on the read-only mounted disk image matched the release build byte for byte.

## 0.4.0 (build 44)

- The local provider, language, shortcut, audio, and panel suites passed on Apple silicon. A separate SpeechTranscriber probe recognized machine-generated speech before capture ended. The WebKit fixtures cover PCM delivery to the website, keeping dictation alive while the panel is hidden, and replacing the live preview with text returned by the website.
- Six one-second samples of the idle native FloatChat process reported 0.0% CPU at the tool’s displayed precision and 36 MB of memory. Website content uses separate WebKit processes. This sample describes the app process and does not measure browser or active speech-model cost.
- Website audio starts with consent for the active HTTPS page. The relay binds audio pulls to the same page and its session token. The floating captions reuse the approved PCM, use bounded buffers, and stop processing when the session ends. Apple manages the optional language model separately from the app bundle.
- The app targets macOS 14 or later and has arm64 and x86_64 slices. Audio mixing requires macOS 14.2 or later. Live captions require macOS 26 or later and supported hardware and language. The published packages use ad-hoc signing. The 2.58 MB ZIP and 3.12 MB DMG passed packaging and checksum verification.

## 0.3.4

- The four local AppKit and WebKit regression suites passed. Fixtures cover saved pin titles and drafts, concurrent and delayed reply detection, and translucency during reloads and conversation layout changes.
- The independently built local releases signed with the same identity kept the tested ChatGPT and Claude sign-ins and all 14 saved settings. The update from build 18 to 19 did not show a Keychain prompt.
- Public 0.3.4 uses a universal build with ad-hoc signing. The reusable local identity is specific to the test Mac. Developer ID notarization and in-app updates are described in the release guide.

## 0.3.3

- All five local regression suites passed on macOS. The universal 0.3.3 DMG and ZIP were built from the same app bundle with arm64 and x86_64 slices.
- The README images were captured from a signed-out preview with transparent corners. The General screenshot shows separate instant and pinned retention settings.

The checks below record the local builds that went into 0.3.3.


### Build 12 (local)

- The WebKit fixture covers an inset footer behind a rounded composer and verifies that the input remains opaque.

### Build 11 (local)

- The native panel test covers typing after tab switches, writing-suggestion settings on focus, translucent drawer tint without a WebKit backdrop filter, and zero surface scans during simulated streaming. All five local suites passed.

### Build 10 (local)

- A WebKit fixture opens a drawer over a split layout, verifies the pane backgrounds and foreground opacity, then closes the drawer. The fixture repeats the streaming check after the drawer closes.

### Build 9 (local)

- The panel regression covers the footer behind the composer, verifies that the composer stays opaque, and checks that streaming text does not trigger surface sampling.

### Build 8 (local)

- The provider test retains more than three parked pages and checks independent instant and pin deadlines, immediate release, and migration from the old shared duration.
- The panel test replaces a WebKit canvas in place, checks that translucency returns while text opacity remains at one, and verifies that a pin restores its saved conversation after navigating away.

## 0.3.2 (published as build 6)

- All five local self-tests passed. The panel regression covers independent Settings and chat windows, whole-web-view opacity, offline status recovery, keyboard delivery after switching, draft retention, and eviction. The provider test covers separate pin and instant zoom levels, Doubao registration, and rejection of authentication fragments.
- The isolated macOS app was used to inspect the translucent web page and adjust a per-chat zoom slider. The full set of signed-in provider microphone, camera, passkey, and upload flows remains outside this run.
- The universal package keeps the original macOS bundle identifier and uses ad-hoc signing.

## 0.3.0 (Quick Chat Omni)

## Local checks

- All five debug self-tests passed on the host Mac. The mounted 0.3.0 DMG contains build 4 with arm64 and x86_64 slices, both targeting macOS 14.0. The mounted app and the extracted ZIP passed signature checks. Both downloads match the SHA-256 manifest.

- The provider tests cover URL validation, duplicate rejection, order persistence, independent pinned links, unpinning, language headers, and expiry of the oldest pages after the three-page cap.
- The panel test uses an isolated preferences suite, nonpersistent WebKit pages, and a temporary pasteboard. It exercises the marked-text dismissal guard, native text copy and paste, preservation of an unsent WebKit draft across a switch, hidden selection without attaching a page, and immediate release when hiding. It also verifies the error state of a parked page and recovery of a frame placed outside the visible displays.
- The language tests read navigator language from a real WebKit document in English and Simplified Chinese. The shortcut tests exercise registration conflicts and reserved keys. The inherited keymap tests cover opt-in ChatGPT shortcut integration and rollback.
- Source review covered camera and microphone shutdown during hide and switch, permission prompts limited to the selected visible website, HTTPS main-frame navigation, and rechecking the selected view when an upload picker closes. WebKit performs TLS verification.
- Download destinations have unique names within FloatChat and remain associated with each active download across tab changes. Completion offers a brief Finder action when the panel is visible. Download logging records events and error codes.
- The Grok mark is bundled. Custom favicons are retrieved with a separate cookieless HTTPS session, resized and cached locally. Both READMEs describe clearing website sign-ins before uninstalling and removing local data afterward.

## Installed-app checks

- Upgraded the existing Applications bundle to 0.3.0 under the same bundle identifier. ChatGPT opened with its existing sign-in.
- Pasted mixed English and Chinese text into a temporary ChatGPT composer. Switched to Claude and back with the keyboard and verified the unsent text survived. Claude redirected to its HTTPS sign-in page.
- Opened Settings from the panel, verified the General controls for launch at login, language, retention, shortcuts and privacy, then closed Settings and verified that the composer regained focus.

## Remaining manual coverage

- In a signed-in WebKit composer using Simplified Chinese Pinyin, type a syllable. Press Escape to dismiss composition, press Escape again to hide, then reopen. Copy and paste a draft with ⌘C and ⌘V, switch providers with ⌘1–9, and confirm the original draft stays unsent and intact.
- Open the panel from a different app, type immediately, change Spaces, and return. Click another application during the transition and confirm FloatChat leaves it focused. Close FloatChat from the foreground and verify focus returns to the previous app. Move it to an external monitor and disconnect that monitor.
- Start camera or microphone capture on a supported website. Switch tabs, hide, and reopen. Capture should stop and a website must ask the user to start it again.
- Download an attachment while the panel is visible and again while it is hidden. Check Downloads and confirm Finder opens only after **Show in Finder** is clicked. Try two concurrent downloads with the same suggested name.
- Try a real provider redirect, sign-in, passkey, screenshot drop, and file upload. Use the default browser where a provider restricts the embedded experience. Browser handoff opens the current URL and browser sign-in is separate.
- Try Launch at Login after installing in Applications, including the System Settings approval state. Check the localized General settings and website editing.
- Local packages use ad-hoc signing. Public Developer ID signing and Apple notarization require credentials unavailable on this Mac. macOS may require first-launch approval for the local packages.

The prior release checks are available in the source history under the original tags listed in the [version history](../CHANGELOG.md).
