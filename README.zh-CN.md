<div align="center">
  <img src="Resources/AppIcon-FloatChat-1024.png" width="104" alt="FloatChat 应用图标">
  <h1>FloatChat</h1>
  <p><strong>常用的聊天网站，集中在一个 Mac 悬浮窗口里。</strong></p>
  <p><a href="https://github.com/elvinzhao10/FloatChat/releases/latest"><strong>下载 Mac 版</strong></a> · <a href="README.md">English</a> · <a href="CHANGELOG.md">更新日志</a></p>
  <p>macOS 14 或更高版本 · 支持 Apple 芯片和 Intel Mac</p>
  <p>FloatChat 把你常用的聊天网站放进一个小巧的 macOS 原生悬浮窗口。它使用 Swift、AppKit 和 macOS 自带的 WebKit，无需打包独立的浏览器运行环境。闲置页面会按设置释放。</p>
  <p>直接在各个网站上登录。WebKit 在本机保存 FloatChat 的登录状态，与默认浏览器分开。FloatChat 无需单独注册账号或提供 API 密钥。你可以在使用其他 Mac 应用时保留悬浮窗口，也可随时在默认浏览器中打开当前页面。</p>
  <p><img src="docs/images/panel.png" width="350" alt="FloatChat 圆角悬浮窗口，顶部显示当前网站 ChatGPT"></p>
  <p><img src="Resources/Providers/chatgpt.png" width="24" height="24" alt="ChatGPT"> <img src="Resources/Providers/claude.png" width="24" height="24" alt="Claude"> <img src="Resources/Providers/deepseek.png" width="24" height="24" alt="DeepSeek"> <img src="Resources/Providers/kimi.png" width="24" height="24" alt="Kimi"> <img src="Resources/Providers/gemini.png" width="24" height="24" alt="Gemini"> <img src="Resources/Providers/perplexity.png" width="24" height="24" alt="Perplexity"> <img src="Resources/Providers/copilot.png" width="24" height="24" alt="Copilot"> <img src="Resources/Providers/grok.png" width="24" height="24" alt="Grok"> <img src="Resources/Providers/doubao.png" width="24" height="24" alt=""></p>
  <p>内置 9 个平台，也可添加你常用的聊天网站。</p>
</div>

## 安装与启动

1. 下载 **DMG**，打开后将 **FloatChat** 拖入**应用程序**文件夹。ZIP 版包含同一个应用。
2. 从**应用程序**打开 FloatChat。之后可点击菜单栏图标重新打开窗口，或在**设置 → 通用**启用全局快捷键 **⌃Space**。
3. 点击网站图标并使用已有账户登录。FloatChat 无需 API 密钥。

想再看一次引导，请打开**设置 → 通用 → 查看快速入门**。在引导中选择**快捷键设置**，即可查看并启用当前快捷键。

<p align="center"><img src="docs/images/quick-start.png" width="320" alt="FloatChat 快速入门"></p>

<details>
<summary>如果 macOS 阻止首次启动</summary>

首次启动使用临时签名的版本时，macOS 可能要求手动批准。尝试打开应用后，确认安装包来自项目的官方发布页，然后选择**系统设置 → 隐私与安全性 → 仍要打开**。[Apple 的安全打开应用指南](https://support.apple.com/zh-cn/102445)

</details>

## 使用悬浮窗口

| 操作 | 方法 |
| --- | --- |
| 切换聊天 | 点击标签图标切换，或按 **⇧⌘F** 打开总览。用 **↑** 和 **↓** 选择聊天，按 **Return** 切换或按 **Esc** 取消。按 **⌃Tab**、**⌃⇧Tab** 或 **⌘1–9** 切换。选择 **… → 显示标签栏** 切换图标栏。 |
| 管理聊天 | 右键点击总览中的条目，可复制页面链接、调整缩放或添加账号。在 **…** 中可以重置窗口大小、放大或还原。 |
| 固定会话 | 点击图钉保存当前会话。在总览中右键点击固定会话可重命名或关闭。 |
| 调整网页大小 | 按 **⌘+** 或 **⌘−** 缩放，按 **⌘0** 还原。也可以在**设置 → 聊天**中用每个聊天旁的滑块独立调整缩放。 |
| 移动或调整大小 | 拖动窗口顶部移动，拖动角落调整大小，双击顶部放大或还原。 |
| 在浏览器中继续 | 点击工具栏中的**在浏览器中打开**，在默认浏览器中打开当前页面。网站要求在浏览器登录或上传时，也可以用这个入口。 |
| 上传或下载文件 | 网站支持时，可使用上传按钮、粘贴或拖入文件。打开菜单栏中的 Float Chat 菜单，选择**下载**可查看进度，或选择最近下载的文件以在访达中显示。 |

添加文件时，窗口会临时增高。使用默认窗口高度时，打开固定会话也会自动增高。可拖动窗口角落自定义高度，或在**聊天总览 → … → 动态调整窗口大小**中关闭。

## 在聊天之间传递文件

在聊天中按 **⌘V** 粘贴截图或访达中的文件。如果网页没有处理粘贴操作，FloatChat 会把项目放到暂存栏。文件夹会直接进入暂存栏。若想先保留在本地，请打开**聊天总览**，按 **⌘V** 或选择 **… → 粘贴到暂存栏**，需要时再拖到聊天中。

将文件或文件夹拖到**聊天窗口上半部**，看到暂存提示后松开。拖到下半部的输入框附近可直接使用网站的上传功能。

- 拖动文件叠放图标可将所有文件一起添加到支持上传的聊天，或复制到访达文件夹。
- 点击展开列表，可单独拖动、快速查看或移除文件。同名项目会显示上级文件夹。只有一个文件时，点击即可预览。
- 右键点击可复制全部文件或在访达中显示。启用 macOS 弹簧载入后，拖动文件时悬停在聊天图标上即可切换。

在总览中选择 **… → 暂存最近下载的文件** 可再次使用下载的文件。

每个文件夹作为一个项目保留，暂存栏不会扫描或展开文件夹。能否直接上传文件夹取决于网站。

切换聊天时，暂存栏会保留本地文件引用，直到移除文件或退出应用。只有主动添加附件时，网站才会收到文件。清空暂存栏会保留原文件。

<p align="center"><img src="docs/images/overview.png" width="275" alt="聊天总览与固定会话示例"> <img src="docs/images/drop.png" width="275" alt="聊天窗口上半部的暂存提示"> <img src="docs/images/shelf.png" width="275" alt="聊天窗口上方暂存的文件夹和两个文档"></p>

## 录制音频或听写

| 操作 | 方法 |
| --- | --- |
| 附加录音以整理笔记或转录 | 点击 FloatChat 的**录制并附加音频**。隐藏窗口或切换聊天时，录音仍会继续。点击工具栏按钮或悬浮红点停止。支持音频附件的 ChatGPT 会话会收到 M4A，由你检查并发送。 |
| 将语音转换为可编辑文字 | 在**设置 → 通用 → 录音**启用**网页听写**。点击网页里的麦克风，再选择**共享 Mac 音频**。在网页中结束听写，文字会返回到聊天输入框。 |
| 隐藏窗口时查看实时字幕 | 启用**隐藏窗口时预览听写**。开始网页听写后，按 **⌘M** 隐藏 FloatChat，再点击红点展开字幕。在运行 macOS 26 或更高版本的受支持 Mac 上，实时字幕由 Apple 的设备端模型生成。首次使用可能需要下载所选语言的模型。 |

<p align="center"><img src="docs/images/dictation-captions.png" width="278" alt="展开 FloatChat 悬浮录音圆点后显示的实时字幕"></p>

在 macOS 14.2 或更高版本中，录音和网页听写可同时使用麦克风和 Mac 播放的声音，包括耳机里的声音。macOS 可能要求你授权录制系统音频。临时录音附件会在一小时后过期，可开启**在下载文件夹保留副本**。FloatChat 的实时字幕仅在你的 Mac 上处理。网页听写会将你授权共享的音频发送给聊天网站。

## 添加你常用的聊天网站

1. 点击齿轮图标或按 **⌘,**，然后选择**聊天**。
2. 在底部输入网站名称和 HTTPS 地址，例如 `https://chat.example.com`，然后点击 **＋**。
3. 点击悬浮窗口中新增的图标，直接在网站上登录。

<p align="center"><img src="docs/images/websites.png" width="460" alt="聊天设置页面，底部显示网站名称、地址和添加按钮"></p>

设置可以与悬浮窗口同时打开。在**聊天**中可以拖动排序、隐藏网站、点击铅笔修改内置或自定义网站的名称和地址，或为固定会话重命名。点击网站图标即可选取本地图片、恢复网站图标或刷新图标。右键点击标签可查看当前主机名或调整网页缩放。打开**通用 → 悬浮窗口**可选择打开位置、点击外部时隐藏，或用滑块调整背景透明度。点击百分比可将透明度恢复到 40%。滑块控制网页背景下方的毛玻璃效果。文字、图标与嵌入媒体保持原有的不透明度。macOS 26 及以上使用液态玻璃效果。

<p align="center"><img src="docs/images/general.png" width="460" alt="通用设置中的快速入门、快捷键和悬浮窗口选项"></p>

## 页面保留与登录

FloatChat 会保留闲置聊天的实时页面。在**设置 → 通用 → 保留闲置的聊天**中，可以分别设置即时聊天和固定会话的保留时长。切换或隐藏窗口时开始计时。到期后，即时聊天会从起始页面重新开始，固定会话则打开已保存的链接。登录状态会保留。本次运行期间，FloatChat 可以恢复 ChatGPT 或 Claude 固定会话中未发送的纯文本草稿。页面释放后，附件和格式可能丢失。

在**设置 → 通用 → 显示回复指示灯**中启用后，后台生成回复的标签会显示小圆环。窗口隐藏时，点按可拖动的指示灯可重新打开最近一个正在生成的聊天。检测取决于网站是否提供可识别的停止按钮。将光标悬停在设置中的 **?** 上可查看说明。

FloatChat 与默认浏览器分别管理登录状态。隐藏或移除网站会保留它的本地登录。自定义网站图标通过独立的 HTTPS 会话直接向该网站获取，不携带聊天页面的 Cookie。

<details>
<summary>清除网站数据或卸载</summary>

卸载前，选择**设置 → 通用 → 隐私 → 清除所有网站登录…**并等待完成。此操作会清除 FloatChat 的本地网站数据。如果已经卸载，可从官方发布页重新安装，完成清除后退出并再次卸载。

如需手动清理，先退出 FloatChat。在 Finder 中按 **⇧⌘G**，分别检查 `~/Library/WebKit`、`~/Library/HTTPStorages` 和 `~/Library/Caches`。如果存在名为 `dev.quickchat.omni` 的文件夹，仅将该文件夹移入废纸篓。存储位置可能因 macOS 版本而异。需要完整清除登录时，建议使用应用内功能。

</details>

## 项目

[发布记录](https://github.com/elvinzhao10/FloatChat/releases) · [更新日志](CHANGELOG.md) · [安全说明](SECURITY.md) · [发布检查](docs/RELEASE-AUDIT.md) · [MIT 许可证](LICENSE)

<details>
<summary>从源代码构建</summary>

安装 macOS 26 或更新版本的 SDK 后运行 `make app`。应用会生成在 `build/FloatChat.app`。测试、自动更新与签名发布见[发布指南](docs/releases.md)。

</details>

基于 [shuaibird/Quick-Chat](https://github.com/shuaibird/Quick-Chat) 开发。各网站的名称与图标归其权利人所有。
