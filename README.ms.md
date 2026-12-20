<p align="center"><img src="docs/assets/logo.png" width="88" alt="Memozia"></p>

<h1 align="center">Memozia</h1>

<p align="center"><strong>Rakam mesyuarat. Simpan transkrip, ringkasan dan tindakan susulan di satu tempat.</strong><br>Pembantu mesyuarat natif macOS dengan pemprosesan pada peranti serta pilihan sambungan ke perkhidmatan setempat atau awan.</p>

<p align="center" dir="ltr"><a href="README.md">English</a> · <a href="README.zh-CN.md">简体中文</a> · <a href="README.ja.md">日本語</a> · <a href="README.ko.md">한국어</a> · <a href="README.es.md">Español</a> · <a href="README.fr.md">Français</a><br>
  <a href="README.ru.md">Русский</a> · <a href="README.ar.md">العربية</a> · <a href="README.th.md">ไทย</a> · Bahasa Melayu · <a href="README.vi.md">Tiếng Việt</a> · <a href="docs/PRODUCT_REFERENCE.md#繁體中文">繁體中文</a></p>

Halaman ini dalam bahasa Melayu. Tangkapan skrin menunjukkan antara muka bahasa Inggeris; aplikasi belum menyediakan antara muka bahasa Melayu.

![Antara muka Memozia dalam bahasa Inggeris yang memaparkan ringkasan mesyuarat, keputusan utama dan tugasan untuk disemak dalam mod biasa](docs/assets/screenshots/en/03-summary.png)

## Mula menggunakan

1. **Pasang versi pratonton** (cip Apple, macOS 15 atau lebih baharu). Muat turun fail `-arm64.zip` daripada [Releases](https://github.com/oceanix-pr/Memozia/releases), nyahmampatkannya dan pindahkan `Memozia.app` ke folder Applications.
2. **Rakam atau import.** Buka aplikasi, terima dasar privasi, kemudian mulakan rakaman mesyuarat atau seret fail audio atau video ke tetingkap. Untuk rakaman baharu, pilih mesyuarat dalam talian atau bersemuka.
3. **Hasilkan transkrip.** Pilih rakaman dan klik **Transcribe**. Mod biasa menggunakan pengecaman pertuturan pada peranti dalam macOS 26 atau lebih baharu, dan WhisperKit pada sistem terdahulu. Ikut arahan untuk menyediakan komponen atau model bahasa yang diperlukan.
4. **Semak dan susuli.** Gunakan **One-Click Processing** atau hasilkan ringkasan secara berasingan. Muat turun model Qwen3.5-2B terbina dalam apabila diminta, semak ringkasan dan tugasan, kemudian sahkan sebelum menulis ke Reminders.

## Daripada mesyuarat kepada tindakan seterusnya

Bandingkan transkrip yang mempunyai cap masa dan label penutur dengan rakaman asal. Baca ringkasan, semak tugasan yang dicadangkan dan pilih perkara yang hendak dihantar ke Reminders macOS.

<table>
  <tr>
    <td width="50%"><a href="docs/assets/screenshots/en/02-transcript.png"><img src="docs/assets/screenshots/en/02-transcript.png" alt="Transkrip dengan cap masa dan label penutur bagi setiap petikan dalam antara muka bahasa Inggeris"></a></td>
    <td width="50%"><a href="docs/assets/screenshots/en/04-action-items.png"><img src="docs/assets/screenshots/en/04-action-items.png" alt="Tiga tugasan untuk disemak, individu yang bertanggungjawab dan butang Write to Reminders dalam antara muka bahasa Inggeris"></a></td>
  </tr>
  <tr><td align="center">Semak transkrip</td><td align="center">Semak tugasan</td></tr>
</table>

## Mulakan dengan fungsi asas

- **Mod biasa (Normal mode):** rakaman, transkripsi, ringkasan, tugasan, tangkapan skrin dan nota dalam antara muka ringkas. [Pustaka](docs/assets/screenshots/en/01-workspace.png) menggabungkan rakaman dan nota dalam senarai yang boleh dicari.
- **Mod Pro:** model tersuai, profil suara, kamus, analisis video, rakaman skrin, operasi berkelompok dan penyuntingan terperinci. Aktifkan dalam **Settings → About**. Kedua-dua mod menggunakan rakaman dan nota yang sama.
- **Pilihan model:** gunakan Qwen3.5-2B setempat yang terbina dalam, sambungkan [Ollama atau LM Studio](docs/articles/local-meeting-notes.md), atau tetapkan penyedia awan. Mod Pro turut menyokong alamat perkhidmatan tersuai yang serasi dengan OpenAI.
- **Bahasa:** dalam Settings → About, terdapat [21 pilihan bahasa dan variasi wilayah untuk antara muka](docs/PRODUCT_REFERENCE.md#multilingual-support-today). Pilih bahasa transkripsi dan ringkasan dalam tetapan pertuturan. Bahasa Melayu tersedia untuk halaman penerangan ini.

<details>
<summary>Lawatan antara muka selama 24 saat</summary>

[![Lawatan Memozia yang menunjukkan pustaka, transkrip dengan label penutur, ringkasan mesyuarat dan semakan tugasan](docs/assets/demo/memozia-workflow.gif)](docs/assets/demo/memozia-workflow.mp4)

[Tonton atau muat turun MP4](docs/assets/demo/memozia-workflow.mp4). Tayangan slaid tanpa bunyi ini memaparkan antara muka bahasa Inggeris. Semua tangkapan skrin menggunakan mesyuarat rekaan untuk menunjukkan langkah penggunaan. Tempoh tayangan tidak menggambarkan kelajuan pemprosesan model.

</details>

## Penghargaan reka bentuk

Terima kasih kepada DickWu kerana membangunkan [Apple Design Skill](https://github.com/dickwu/apple-design-skill), yang menjadi rujukan kami untuk menyemak antara muka Memozia pada macOS berpandukan Human Interface Guidelines Apple.

## Pelancaran pertama dan persediaan

Versi pratonton menggunakan tandatangan ad hoc dan belum melalui proses pengesahan Apple (notarization). Jika macOS menghalang pelancaran, ikut [panduan Apple](https://support.apple.com/en-us/102445). Xcode tidak diperlukan untuk menggunakan aplikasi.

Kebenaran diminta apabila fungsi digunakan: mikrofon atau audio sistem untuk merakam, akses skrin untuk tangkapan, dan Reminders untuk mengeksport tugasan. Model mungkin perlu dimuat turun sebelum pemprosesan setempat. Model terbina dalam berjalan dalam aplikasi; Ollama dan LM Studio memerlukan perkhidmatan setempat masing-masing dihidupkan. Buka **Help → Getting Started** untuk panduan mod semasa.

## Pengendalian data

Rakaman dan nota disimpan pada Mac secara lalai. Transkripsi awan memuat naik audio; model bahasa atau penglihatan jauh menerima kandungan yang diperlukan untuk permintaan. Penyamaran maklumat peribadi dalam teks secara setempat tidak meliputi audio, imej atau bingkai video. Kunci API dan penyulitan disimpan dalam Keychain macOS. Muat turun model dan semakan kemas kini juga menggunakan rangkaian.

## Maklumat lanjut dan sumbangan

- [Nota mesyuarat setempat](docs/articles/local-meeting-notes.md) · [Mikrofon dan audio sistem](docs/articles/macos-audio-capture.md) · [Rakaman panjang dan pemulihan](docs/articles/long-recording-recovery.md) — dalam bahasa Inggeris.
- [Rujukan produk](docs/PRODUCT_REFERENCE.md) · [Bina daripada sumber](docs/BUILDING.md) · [Panduan penyumbang](CONTRIBUTING.md).
- Laporan pepijat dan cadangan: [oceanix-pr@outlook.com](mailto:oceanix-pr@outlook.com).
- [Dasar keselamatan](SECURITY.md) · [Notis pihak ketiga](THIRD_PARTY_NOTICES.md).

Kod sumber diterbitkan di bawah [Lesen MIT](LICENSE). Pustaka, kamus dan model yang dimuat turun secara berasingan mengekalkan lesen masing-masing. Lesen kod sumber tidak memberikan hak tanda dagangan bagi nama atau ikon Memozia.
