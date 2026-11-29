<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>録音を文字起こし、要約、タスクへ。ローカル処理に対応した Mac 用会議アシスタント。</strong></p>

<p align="center"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · 日本語 · <a href="README.ko.md">한국어</a></p>

## 使い始める

1. **プレビュー版をインストール**（Apple シリコン、macOS 15 以降）　[Releases](https://github.com/oceanix-pr/Memozia/releases) の **Assets** から末尾が `-arm64.zip` のファイルをダウンロードして展開し、`Memozia.app` を「アプリケーション」に移します。
2. **起動**　「アプリケーション」から Memozia を開き、プライバシーポリシーに同意したら、短い会話の録音（M4A、MP3、WAV）をウインドウにドラッグします。
3. **文字起こし**　録音を選び、「文字起こし」をクリックします。音声認識の準備を求められたら、画面の案内に従ってください。完了すると、同じタブに時刻付きのテキストが表示されます。

[初回起動と設定](#初回起動と設定) · [技術記事](docs/articles/README.md) · [開発に参加](CONTRIBUTING.md)

## 会議の記録から次のアクションへ

マイクとシステム音声を録音するか、既存の音声・動画を読み込みます。話者ラベル付きの文字起こしと要約を確認し、タスクを編集してから「リマインダー」への書き込みを選べます。

<table>
  <tr>
    <td width="33%"><a href="docs/assets/screenshots/ja/02-transcript.png"><img src="docs/assets/screenshots/ja/02-transcript.png" alt="話者ラベル付きの文字起こし"></a></td>
    <td width="33%"><a href="docs/assets/screenshots/ja/03-summary.png"><img src="docs/assets/screenshots/ja/03-summary.png" alt="会議の要約"></a></td>
    <td width="33%"><a href="docs/assets/screenshots/ja/04-action-items.png"><img src="docs/assets/screenshots/ja/04-action-items.png" alt="編集可能なタスク"></a></td>
  </tr>
  <tr><td align="center">文字起こし</td><td align="center">要約</td><td align="center">タスク</td></tr>
</table>

### 45 秒のワークフローデモ

[![Memozia のワークフロー](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[MP4 を見る・ダウンロードする](docs/assets/demo/memozia-workflow.mp4)。英語 UI の実際のウインドウを録画しています。事前に用意した架空の会議データを使い、操作の流れを示しています。文字起こしや推論の処理時間を示すものではありません。

## 初回起動と設定

1. **初回起動。** プレビュー版はアドホック署名で配布しており、Apple の公証は受けていません。macOS で起動がブロックされた場合は、[Apple の案内](https://support.apple.com/ja-jp/102445)を確認してください。
2. **モデルの準備。** 最初の文字起こしでアプリの案内に従い音声モデルを準備します。ローカルで要約やタスクを作るには、実行中の [Ollama または LM Studio](docs/articles/local-meeting-notes.md) に接続します。クラウドサービスも設定でき、送信される内容は選んだ設定によって変わります。
3. **録音・読み込み。** 会議を録音するか、音声・動画を読み込みます。録音元に応じてマイクやシステムオーディオ録音を許可してください。画面へのアクセスはスクリーンショットや画面収録のときに必要です。
4. **確認して活用。** ワンクリック処理を使うか、文字起こし・要約・タスク抽出を個別に行います。結果を確認、編集した後で「リマインダー」への書き込みを選びます。

## 主な機能

- WhisperKit によるデバイス上の文字起こし。ローカル言語モデルを組み合わせれば、モデルの準備後は要約とタスクもローカルで処理できます。
- SwiftUI、メニューバー、マイクとシステム音声の録音、任意の「リマインダー」連携。
- 録音、文字起こし、要約、タスクを同じ項目にまとめるファイル中心の保存方式。
- スクリーンショットの注釈、OCR、テキスト・画像ノート、音声・動画の読み込み。
- OpenAI 互換エンドポイント、Ollama、LM Studio、21 の UI ロケール。

## データの扱い

記録とノートは標準で Mac に保存されます。クラウド文字起こしは音声を、リモートの言語・画像モデルは必要なテキストや画像などを送信します。テキストのマスキングは画像や動画フレームには適用されません。API キーと暗号化キーは macOS キーチェーンを使います。モデルのダウンロードと更新確認も通信を行います。

不具合の報告や機能の要望は [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com) にお送りください。

[貢献ガイド](CONTRIBUTING.md) · [ソースからのビルド](docs/BUILDING.md) · [技術記事](docs/articles/README.md)

ソースコードは [MIT ライセンス](LICENSE) です。依存ライブラリ、辞書、ダウンロードしたモデルにはそれぞれのライセンスが適用されます。名称やアイコンなどの商標利用権はソースコードのライセンスに含まれません。
