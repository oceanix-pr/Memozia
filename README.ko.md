<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>녹음을 전사, 요약, 할 일로 정리하는 로컬 우선 Mac 회의 도우미.</strong></p>

<p align="center"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · 한국어</p>

## 시작하기

1. **미리보기 설치** (Apple Silicon, macOS 15 이상). [Releases](https://github.com/oceanix-pr/Memozia/releases)의 **Assets**에서 이름이 `-arm64.zip`으로 끝나는 파일을 받습니다. 압축을 풀고 `Memozia.app`을 응용 프로그램 폴더로 옮깁니다.
2. **앱 열기.** 응용 프로그램 폴더에서 Memozia를 열고 개인정보 처리방침에 동의한 뒤, 말소리가 담긴 짧은 녹음 파일(M4A, MP3 또는 WAV)을 창으로 끌어놓습니다.
3. **첫 전사 확인하기.** 녹음을 선택하고 **전사** 버튼을 누릅니다. 음성 인식 설정을 요청하면 안내에 따릅니다. 완료되면 같은 탭에서 시간 표시와 함께 전사된 내용을 읽을 수 있습니다.

[첫 실행과 설정](#첫-실행과-설정) · [기술 문서](docs/articles/README.md) · [기여하기](CONTRIBUTING.md)

## 회의 기록에서 다음 작업까지

마이크와 시스템 오디오를 녹음하거나 기존 음성·동영상을 가져옵니다. 화자가 표시된 전사와 요약을 확인하고 할 일을 편집한 뒤 macOS 미리 알림에 쓸지 선택할 수 있습니다.

<table>
  <tr>
    <td width="33%"><a href="docs/assets/screenshots/ko/02-transcript.png"><img src="docs/assets/screenshots/ko/02-transcript.png" alt="화자가 표시된 전사"></a></td>
    <td width="33%"><a href="docs/assets/screenshots/ko/03-summary.png"><img src="docs/assets/screenshots/ko/03-summary.png" alt="구조화된 회의 요약"></a></td>
    <td width="33%"><a href="docs/assets/screenshots/ko/04-action-items.png"><img src="docs/assets/screenshots/ko/04-action-items.png" alt="편집 가능한 할 일"></a></td>
  </tr>
  <tr><td align="center">전사</td><td align="center">요약</td><td align="center">할 일</td></tr>
</table>

### 45초 작업 흐름 데모

[![Memozia 작업 흐름](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[MP4 보기 또는 다운로드](docs/assets/demo/memozia-workflow.mp4). 영어 UI의 실제 앱 창을 녹화했습니다. 미리 준비한 가상의 회의 데이터로 조작 흐름을 보여 주며 전사나 모델 추론의 실제 처리 시간을 나타내지 않습니다.

## 첫 실행과 설정

1. **첫 실행.** 미리보기 버전은 임시 서명을 사용하며 Apple의 공증을 받지 않았습니다. macOS가 앱 실행을 차단하면 [Apple 안내](https://support.apple.com/ko-kr/102445)를 확인하세요.
2. **모델 준비.** 처음 전사할 때 앱 안내에 따라 음성 모델을 준비합니다. 요약과 할 일을 로컬에서 만들려면 실행 중인 [Ollama 또는 LM Studio](docs/articles/local-meeting-notes.md)에 연결합니다. 클라우드 서비스도 설정할 수 있으며 전송되는 내용은 선택한 설정에 따라 달라집니다.
3. **녹음 또는 가져오기.** 회의를 녹음하거나 음성·동영상을 가져옵니다. 녹음 소스에 맞게 마이크 또는 시스템 오디오 녹음 권한을 허용하세요. 화면 접근 권한은 스크린샷이나 화면 녹화에 사용됩니다.
4. **검토하고 활용.** 원클릭 처리를 사용하거나 전사, 요약, 할 일 추출을 따로 실행합니다. 결과를 확인하고 편집한 뒤 macOS 미리 알림에 쓸지 결정합니다.

## 주요 기능

- WhisperKit을 이용한 기기 내 전사. 로컬 언어 모델을 함께 쓰면 모델 준비 후 요약과 할 일도 로컬에서 처리할 수 있습니다.
- SwiftUI, 메뉴 막대, 마이크 및 시스템 오디오 녹음, 선택 가능한 미리 알림 연동.
- 녹음, 전사, 요약, 할 일을 하나의 항목으로 묶는 파일 중심 저장 방식.
- 스크린샷 주석, OCR, 텍스트·이미지 노트, 음성·동영상 가져오기.
- OpenAI 호환 엔드포인트, Ollama, LM Studio, 21개 UI 로캘.

## 데이터 처리

기록과 노트는 기본적으로 Mac에 저장됩니다. 클라우드 전사는 음성을, 원격 언어·시각 모델은 요청에 필요한 텍스트나 이미지 등을 전송합니다. 텍스트 비식별화는 이미지와 동영상 프레임에는 적용되지 않습니다. API 키와 암호화 키는 macOS 키체인을 사용합니다. 모델 다운로드와 업데이트 확인도 네트워크를 사용합니다.

버그 신고와 기능 요청은 [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com)으로 보내 주세요.

[기여 가이드](CONTRIBUTING.md) · [소스 빌드](docs/BUILDING.md) · [기술 문서](docs/articles/README.md)

소스 코드는 [MIT 라이선스](LICENSE)입니다. 의존 라이브러리, 사전, 다운로드한 모델에는 각자의 라이선스가 적용됩니다. 이름이나 아이콘 등의 상표 사용권은 소스 코드 라이선스에 포함되지 않습니다.
