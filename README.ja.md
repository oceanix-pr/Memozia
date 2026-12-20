<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>会議を録音し、文字起こし・要約・次のアクションを一か所に。</strong><br>デバイス上で文字起こしと要約を行える、Mac 用のネイティブ会議アシスタント。別のローカルサービスやクラウドにも接続できます。</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · 日本語 · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · <a href="README.ms.md">Bahasa Melayu</a> · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

![Memozia の通常モードで会議の要約、決定事項、確認待ちのタスクを表示した画面](docs/assets/screenshots/ja/03-summary.png)

## 使い始める

1. **プレビュー版をインストール**（Apple シリコン、macOS 15 以降）。[Releases](https://github.com/oceanix-pr/Memozia/releases) から末尾が `-arm64.zip` のファイルをダウンロードし、展開して `Memozia.app` を「アプリケーション」に移します。
2. **録音・読み込み。** 起動してプライバシーポリシーに同意したら、会議の録音を開始するか、音声・動画ファイルをウインドウにドラッグします。新しく録音するときはオンライン会議か対面会議を選びます。
3. **文字起こし。** 録音を選び「文字起こし」をクリックします。通常モードでは macOS 26 以降でシステムのオンデバイス音声認識、それ以前では WhisperKit を使用します。必要な準備は画面の案内に従ってください。
4. **確認して活用。** ワンクリック処理を使うか、要約を個別に生成します。必要に応じて内蔵 Qwen3.5-2B モデルをダウンロードし、要約とタスクを確認してから「リマインダー」への書き込みを承認します。

## 会議の記録から次のアクションへ

録音と照らし合わせながら、時刻・話者付きの文字起こしを確認します。要約と提案されたタスクを読み、macOS の「リマインダー」に送る内容を選べます。

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/ja/02-transcript.png"><img src="docs/assets/screenshots/ja/02-transcript.png" alt="発言ごとに時刻と話者を表示した文字起こし画面"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/ja/04-action-items.png"><img src="docs/assets/screenshots/ja/04-action-items.png" alt="確認待ちのタスク 3 件と各担当者、リマインダーに書き込むボタン"></a></td>
  </tr>
  <tr><td align="center">文字起こしの確認</td><td align="center">タスクの確認</td></tr>
</table>

## 基本操作から、必要な機能へ

- **通常モード：** 録音、文字起こし、要約、タスク、スクリーンショット、ノートをシンプルな画面で扱えます。[ライブラリ](docs/assets/screenshots/ja/01-workspace.png)では録音とノートをまとめて検索できます。
- **プロモード：** モデルのカスタマイズ、声紋、辞書、動画理解、画面収録、一括操作、詳細な編集を追加。「設定 → このアプリについて」で有効にできます。録音とノートは両モードで共通です。
- **モデルを選択：** 内蔵のローカル Qwen3.5-2B、[Ollama・LM Studio](docs/articles/local-meeting-notes.md)、クラウドサービスを利用できます。プロモードは独自の OpenAI 互換接続先にも対応します。
- **言語設定：**「設定 → このアプリについて」で [21 種類の UI ロケール](docs/PRODUCT_REFERENCE.md#multilingual-support-today)から選べます。文字起こしと要約の言語は音声設定で選択します。ページ上部のリンクから他の言語の紹介も読めます。

<details>
<summary>24 秒の画面ガイド</summary>

[![Memozia のライブラリ、話者付きの文字起こし、会議の要約、タスクの確認を順に紹介する動画](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[MP4 を見る・ダウンロードする](docs/assets/demo/memozia-workflow.mp4)。英語の画面を使った無音のスライドショーです。すべての画像で架空の会議データを使い、操作の流れを紹介しています。再生時間はモデルの推論時間を示すものではありません。

</details>

## デザインへの謝辞

DickWu 氏が開発した [Apple Design Skill](https://github.com/dickwu/apple-design-skill) に感謝します。Apple の Human Interface Guidelines に沿って Memozia の macOS インターフェースを見直す際の参考になりました。

## 初回起動と設定

プレビュー版はアドホック署名で配布し、Apple の公証は受けていません。macOS にブロックされた場合は [Apple の案内](https://support.apple.com/ja-jp/102445)を確認してください。利用に Xcode は不要です。

権限は必要なときに要求します。録音にはマイクやシステムオーディオ、画面キャプチャには画面へのアクセス、タスクの書き出しには「リマインダー」を使用します。ローカル処理前にモデルのダウンロードが必要な場合があります。内蔵モデルはアプリ内で動作し、Ollama と LM Studio は別途サービスの起動が必要です。初回利用ガイドは「ヘルプ」から開けます。

## データの扱い

録音とノートは標準で Mac に保存されます。クラウド文字起こしは音声を、リモートの言語・画像モデルは必要なテキストや画像などを送信します。テキストのマスキングは音声、画像、動画フレームには適用されません。API キーと暗号化キーは macOS キーチェーンに保存します。モデルのダウンロードと更新確認も通信します。

## 詳しく知る・開発に参加する

- [ローカル会議ノート](docs/articles/local-meeting-notes.md) · [マイクとシステム音声](docs/articles/macos-audio-capture.md) · [長時間録音と復元](docs/articles/long-recording-recovery.md)（英語）
- [製品リファレンス](docs/PRODUCT_REFERENCE.md) · [ソースからのビルド](docs/BUILDING.md) · [貢献ガイド](CONTRIBUTING.md)
- 不具合・機能の要望：[oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com)。
- [セキュリティ方針](SECURITY.md) · [第三者ライセンス表記](THIRD_PARTY_NOTICES.md)

ソースコードは [MIT ライセンス](LICENSE) です。依存ライブラリ、辞書、別途ダウンロードしたモデルには各ライセンスが適用されます。名称やアイコンなどの商標利用権はソースコードのライセンスに含まれません。
