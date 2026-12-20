<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia · 闻墨集</h1>

<p align="center"><strong>录下会议，在同一处核对转写、纪要和待办。</strong><br>原生 Mac 会议助手，支持本机转写和总结，也可连接其他本地或云端服务。</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · 简体中文 · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![Memozia 普通模式下的会议总结，包含主要决策和待核对的任务](docs/assets/screenshots/zh-Hans/03-summary.png)

## 开始使用

1. **安装预览版**（Apple 芯片，macOS 15 或更高版本）。在 [Releases](https://github.com/oceanix-pr/Memozia/releases) 下载以 `-arm64.zip` 结尾的文件，解压后把 `Memozia.app` 移到「应用程序」。
2. **录音或导入。** 打开应用并同意隐私政策，选择「开始会议录音」，或把音频、视频文件拖进窗口。新录音可选择「线上会议」或「面对面会议」。
3. **转成文字。** 选中录音，点击「转写」。普通模式在 macOS 26 及以上使用本机系统语音识别，旧系统使用 WhisperKit；按提示准备相应组件或语言模型。
4. **核对并跟进。** 使用「一键处理」，或单独生成总结。需要时按提示下载内置 Qwen3.5-2B 模型，核对纪要与待办，确认后再写入系统提醒事项。

## 从会议记录到下一步行动

对照录音核对带时间戳、说话人标注的文字，阅读总结，检查提取出的待办，再决定哪些内容写入 macOS 提醒事项。

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/zh-Hans/02-transcript.png"><img src="docs/assets/screenshots/zh-Hans/02-transcript.png" alt="会议转写按发言分段，每段都标有时间和说话人"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/zh-Hans/04-action-items.png"><img src="docs/assets/screenshots/zh-Hans/04-action-items.png" alt="三项待核对的任务、各自的负责人和「写入提醒事项」按钮"></a></td>
  </tr>
  <tr><td align="center">核对转写</td><td align="center">检查待办</td></tr>
</table>

## 先完成会议，再按需开启更多功能

- **普通模式：** 用精简界面完成录音、转写、总结、待办、截图与笔记。[资料库](docs/assets/screenshots/zh-Hans/01-workspace.png)把录音和笔记放在同一个可搜索列表中。
- **专业模式：** 提供自定义模型、声纹、词典、视频理解、录屏、批量操作与详细编辑，在「设置 → 关于」开启。两种模式共用录音与笔记。
- **模型可选：** 可使用内置本地 Qwen3.5-2B，连接 [Ollama 或 LM Studio](docs/articles/local-meeting-notes.md)，或配置云端服务；专业模式还支持自定义 OpenAI 兼容接口。
- **语言设置：** 在「设置 → 关于」可以选择界面语言，共有 [21 个选项](docs/PRODUCT_REFERENCE.md#多语言支持现状)。转写和纪要语言可在「语音转写」中设置。页首列出了这份介绍的其他语言版本。

<details>
<summary>24 秒界面导览</summary>

[![Memozia 操作演示，依次展示资料库、带说话人标注的转写、会议总结和待办核对](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[查看或下载 MP4](docs/assets/demo/memozia-workflow.mp4)。这段无声导览展示了英文界面。所有截图都用虚构的会议内容演示操作流程。导览时长不代表模型的实际推理耗时。

</details>

## 设计致谢

特别感谢 DickWu 开发的 [Apple Design Skill](https://github.com/dickwu/apple-design-skill)，为我们依据 Apple《人机界面指南》审视 Memozia 的 macOS 界面提供了参考。

## 首次打开与设置

预览版采用临时签名，尚未经过 Apple 公证。如果 macOS 阻止打开，请参阅 [Apple 的说明](https://support.apple.com/zh-cn/102445)。使用应用无需安装 Xcode。

应用在使用相应功能时请求权限：录音需要麦克风或系统录音权限，屏幕捕获需要屏幕权限，导出待办时需要提醒事项权限。本地处理前可能需要下载模型；内置模型直接在应用中运行，Ollama、LM Studio 则需要另外启动本地服务。「帮助 → 首次使用指引」提供当前模式的操作教程。

## 数据处理方式

录音与笔记默认保存在本机。选择云端转写会上传音频；选择远端语言或视觉模型，会发送相应文本、图片或视频帧。本地文本脱敏不适用于音频、图片和视频帧。API Key 与加密密钥存放在 macOS 钥匙串。模型下载、更新检查也会联网。

## 了解实现与参与贡献

- [本地会议纪要](docs/articles/local-meeting-notes.md) · [麦克风与系统声音采集](docs/articles/macos-audio-capture.md) · [长录音与恢复](docs/articles/long-recording-recovery.md)（英文，附中文要点）
- [产品参考](docs/PRODUCT_REFERENCE.md) · [源码构建](docs/BUILDING.md) · [贡献指南](CONTRIBUTING.md) · [项目 Wiki](docs/wiki/Home.md)
- Bug 和功能需求：[oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com)。
- [安全政策](SECURITY.md) · [第三方声明](THIRD_PARTY_NOTICES.md)

源代码使用 [MIT 许可证](LICENSE)。第三方依赖、词典和另行下载的模型适用各自许可证；源代码许可证不自动授予 Memozia 名称、图标或商标的使用权。
