<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>회의를 녹음하고 전사, 요약, 다음 작업을 한곳에 모으세요.</strong><br>기기 내 전사와 요약을 지원하는 Mac 네이티브 회의 도우미. 다른 로컬 서비스나 클라우드에도 연결할 수 있습니다.</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · 한국어 · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![회의 요약과 주요 결정 사항, 검토할 할 일을 보여 주는 Memozia 일반 모드 화면](docs/assets/screenshots/ko/03-summary.png)

## 시작하기

1. **미리보기 설치** (Apple Silicon, macOS 15 이상). [Releases](https://github.com/oceanix-pr/Memozia/releases)에서 이름이 `-arm64.zip`으로 끝나는 파일을 받아 압축을 풀고 `Memozia.app`을 응용 프로그램 폴더로 옮깁니다.
2. **녹음 또는 가져오기.** 앱을 열고 개인정보 처리방침에 동의한 뒤 회의 녹음을 시작하거나 음성·동영상 파일을 창으로 끌어놓습니다. 새 녹음은 온라인 회의와 대면 회의 중에서 선택합니다.
3. **전사.** 녹음을 선택하고 **전사**를 누릅니다. 일반 모드는 macOS 26 이상에서 시스템의 기기 내 음성 인식을, 이전 버전에서는 WhisperKit을 사용합니다. 필요한 구성 요소나 언어 모델은 안내에 따라 준비하세요.
4. **검토하고 실행.** 원클릭 처리를 사용하거나 요약을 따로 생성합니다. 필요하면 내장 Qwen3.5-2B 모델을 다운로드하고 요약과 할 일을 검토한 뒤 미리 알림에 쓰기를 승인합니다.

## 회의 기록에서 다음 작업까지

원본 녹음과 비교하며 시간과 화자가 표시된 전사를 확인하세요. 요약과 제안된 할 일을 읽고 macOS 미리 알림에 보낼 내용을 결정할 수 있습니다.

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/ko/02-transcript.png"><img src="docs/assets/screenshots/ko/02-transcript.png" alt="발언마다 시간과 화자가 표시된 회의 전사 화면"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/ko/04-action-items.png"><img src="docs/assets/screenshots/ko/04-action-items.png" alt="검토할 할 일 세 건과 각 담당자, 미리 알림에 쓰기 버튼"></a></td>
  </tr>
  <tr><td align="center">전사 확인</td><td align="center">할 일 검토</td></tr>
</table>

## 간단히 시작하고 필요에 따라 확장

- **일반 모드:** 간결한 화면에서 녹음, 전사, 요약, 할 일, 스크린샷과 노트를 사용합니다. [라이브러리](docs/assets/screenshots/ko/01-workspace.png)에서 녹음과 노트를 함께 검색할 수 있습니다.
- **프로 모드:** 사용자 지정 모델, 성문, 사전, 동영상 이해, 화면 녹화, 일괄 작업과 상세 편집을 추가합니다. **설정 → 정보**에서 켤 수 있으며 두 모드의 녹음과 노트는 같습니다.
- **모델 선택:** 내장 로컬 Qwen3.5-2B, [Ollama·LM Studio](docs/articles/local-meeting-notes.md) 또는 클라우드 서비스를 사용하세요. 프로 모드는 사용자 지정 OpenAI 호환 엔드포인트도 지원합니다.
- **언어 설정:** 설정 → 정보에서 [21개 UI 로캘](docs/PRODUCT_REFERENCE.md#multilingual-support-today) 중 하나를 선택하세요. 전사와 요약에 사용할 언어는 음성 설정에서 선택합니다. 페이지 상단의 링크에서 다른 언어로도 이 소개를 읽을 수 있습니다.

<details>
<summary>24초 화면 안내</summary>

[![Memozia 라이브러리, 화자별 전사, 회의 요약, 할 일 검토 화면을 차례로 보여 주는 영상](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[MP4 보기 또는 다운로드](docs/assets/demo/memozia-workflow.mp4). 영어 인터페이스를 보여 주는 무음 슬라이드쇼입니다. 모든 스크린샷은 가상의 회의 데이터를 사용해 작업 순서를 보여 줍니다. 재생 시간은 모델의 실제 추론 시간을 나타내지 않습니다.

</details>

## 디자인 감사의 말

Apple의 휴먼 인터페이스 가이드라인에 따라 Memozia의 macOS 인터페이스를 검토하는 데 참고가 된 [Apple Design Skill](https://github.com/dickwu/apple-design-skill)을 만든 DickWu에게 감사드립니다.

## 첫 실행과 설정

미리보기는 임시 서명을 사용하며 Apple의 공증을 받지 않았습니다. macOS가 실행을 차단하면 [Apple 안내](https://support.apple.com/ko-kr/102445)를 확인하세요. 사용에 Xcode는 필요하지 않습니다.

필요한 기능을 사용할 때 권한을 요청합니다. 녹음에는 마이크나 시스템 오디오, 화면 캡처에는 화면 접근, 할 일 내보내기에는 미리 알림 권한을 사용합니다. 로컬 처리 전에 모델 다운로드가 필요할 수 있습니다. 내장 모델은 앱에서 실행되며 Ollama와 LM Studio는 별도 서비스를 실행해야 합니다. 도움말에서 현재 모드의 첫 사용 안내를 열 수 있습니다.

## 데이터 처리

녹음과 노트는 기본적으로 Mac에 저장됩니다. 클라우드 전사는 음성을, 원격 언어·시각 모델은 요청에 필요한 텍스트나 이미지 등을 전송합니다. 텍스트 비식별화는 음성, 이미지와 동영상 프레임에는 적용되지 않습니다. API 키와 암호화 키는 macOS 키체인에 저장합니다. 모델 다운로드와 업데이트 확인도 네트워크를 사용합니다.

## 자세히 알아보고 기여하기

- [로컬 회의 노트](docs/articles/local-meeting-notes.md) · [마이크와 시스템 오디오](docs/articles/macos-audio-capture.md) · [장시간 녹음과 복구](docs/articles/long-recording-recovery.md) (영어)
- [제품 참고 문서](docs/PRODUCT_REFERENCE.md) · [소스 빌드](docs/BUILDING.md) · [기여 가이드](CONTRIBUTING.md)
- 버그 신고와 기능 요청: [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com).
- [보안 정책](SECURITY.md) · [타사 라이선스 고지](THIRD_PARTY_NOTICES.md)

소스 코드는 [MIT 라이선스](LICENSE)입니다. 타사 라이브러리, 사전, 별도로 다운로드한 모델에는 각자의 라이선스가 적용됩니다. 이름이나 아이콘의 상표 사용권은 소스 코드 라이선스에 포함되지 않습니다.
