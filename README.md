<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>Record your meeting. Keep the transcript, summary, and next steps together.</strong><br>A native macOS meeting assistant with on-device transcription and summaries, plus optional local and cloud services.</p>

<p align="center" dir="ltr">English · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![Memozia in Normal mode showing a meeting summary, key decisions, and tasks for review](docs/assets/screenshots/en/03-summary.png)

## Get started

1. **Install the preview** (Apple silicon, macOS 15+). Download the `-arm64.zip` from [Releases](https://github.com/oceanix-pr/Memozia/releases), unzip it, and move `Memozia.app` to Applications.
2. **Record or import.** Open the app, accept the privacy policy, then choose **Start Meeting Recording** or drag in an audio or video file. For a new recording, choose an online or in-person meeting.
3. **Transcribe.** Select the recording and click **Transcribe**. On macOS 26+, Normal mode uses Apple’s on-device speech recognition; older systems use WhisperKit. Follow any component or language-model preparation prompts.
4. **Review and follow up.** Use **One-Click Processing**, or generate the summary separately. Download the built-in Qwen3.5-2B model when prompted, review the results and tasks, then confirm before writing to Reminders.

## From a meeting to your next steps

Review timestamped, speaker-labelled text alongside its recording. Read the summary, check the proposed tasks, and decide what to send to macOS Reminders.

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/en/02-transcript.png"><img src="docs/assets/screenshots/en/02-transcript.png" alt="Meeting transcript with timestamps and a speaker label for each segment"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/en/04-action-items.png"><img src="docs/assets/screenshots/en/04-action-items.png" alt="Three tasks marked for review, their owners, and the Write to Reminders button"></a></td>
  </tr>
  <tr><td align="center">Transcript</td><td align="center">Tasks to review</td></tr>
</table>

## A simple start, with room for more

- **Normal mode** keeps recording, transcription, summaries, tasks, screenshots, and notes in a simpler interface. The [workspace](docs/assets/screenshots/en/01-workspace.png) brings recordings and notes into the same searchable list.
- **Pro mode** adds custom speech and language models, voiceprints, dictionaries, video understanding, screen recording, batch operations, and detailed editing. Enable it in **Settings → About**. Both modes share the same recordings and notes.
- **Your choice of models.** Use the built-in local Qwen3.5-2B model, connect [Ollama or LM Studio](docs/articles/local-meeting-notes.md), or configure a cloud provider. Pro mode also supports custom OpenAI-compatible endpoints.
- **Language settings.** Choose from [21 interface locales](docs/PRODUCT_REFERENCE.md#multilingual-support-today) in Settings → About. Set the transcription and summary languages in the speech settings. Use the links above to read this page in other languages.

<details>
<summary>24-second interface tour</summary>

[![Memozia workflow showing the workspace, speaker-labelled transcript, meeting summary, and task review](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[Watch or download the MP4](docs/assets/demo/memozia-workflow.mp4). This silent tour shows the English interface. All screenshots use a fictional meeting to illustrate the workflow. Slide timing does not reflect model inference speed.

</details>

## Design acknowledgments

Special thanks to DickWu for creating [Apple Design Skill](https://github.com/dickwu/apple-design-skill), a reference we used to review Memozia’s macOS interface against Apple’s Human Interface Guidelines.

## First launch and setup

The preview uses ad-hoc signing and has not been notarized by Apple. If macOS blocks it, follow [Apple’s opening instructions](https://support.apple.com/en-us/102445). No Xcode is needed to use the app.

Permissions are requested when needed: microphone and system audio for recording, screen access for capture, and Reminders access when exporting tasks. Model downloads may be needed before local processing. The built-in model runs in the app; Ollama and LM Studio require their own running local service. **Help → Getting Started** explains the current mode.

## Where your data goes

Recordings and notes are stored locally by default. Choosing cloud transcription uploads audio; a remote language or vision model receives the content needed for the request. Local text redaction does not redact audio, images, or video frames. API and encryption keys use macOS Keychain. Model downloads and update checks also use the network.

## Learn, contribute, and report issues

- [Local meeting notes](docs/articles/local-meeting-notes.md) · [Microphone and system audio](docs/articles/macos-audio-capture.md) · [Long recording and recovery](docs/articles/long-recording-recovery.md)
- [Product reference](docs/PRODUCT_REFERENCE.md) · [Build from source](docs/BUILDING.md) · [Contribution guide](CONTRIBUTING.md) · [Architecture](docs/wiki/en/Home.md)
- Bug reports and feature requests: [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com).
- [Security policy](SECURITY.md) · [Third-party notices](THIRD_PARTY_NOTICES.md)

Source code is released under the [MIT License](LICENSE). Third-party libraries, dictionaries, and downloaded models retain their own licenses. The source license does not grant trademark rights to the Memozia name or icon.
