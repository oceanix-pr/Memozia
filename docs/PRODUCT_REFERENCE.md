# Memozia product reference

[English](../README.md) · [简体中文](../README.zh-CN.md) · [日本語](../README.ja.md) · [한국어](../README.ko.md) · [Español](../README.es.md) · [Français](../README.fr.md) · [Русский](../README.ru.md) · [العربية](../README.ar.md) · [ไทย](../README.th.md) · [Bahasa Melayu](../README.ms.md) · [Tiếng Việt](../README.vi.md) · [Build from source](BUILDING.md)

This page retains the detailed product reference in five languages. For installation and first use, start with the product README. Developer setup and build commands are in [BUILDING.md](BUILDING.md).

## 简体中文

Memozia（闻墨集）是一款支持全流程本地处理的多语言原生 macOS 会议助手，使用 SwiftUI 构建。它把会议录音、音视频导入、本地转写、说话人分离、AI 总结、可编辑待办、截图与图片笔记整合在一个可恢复的工作流中。

项目仅支持 macOS 15 及以上版本，不包含 iOS 应用或分享扩展。

### 核心能力

- **可靠采集**：同时录制麦克风与系统音频，使用分片写入、崩溃恢复和磁盘空间保护降低长会议丢失风险。
- **本地语音智能**：macOS 26 及以上可使用系统语音识别，也支持 WhisperKit；使用 sherpa-onnx 完成说话人分离。专业模式提供声纹识别与自定义词典，中文转写支持繁简归一。
- **从记录到行动**：通过全局处理队列串联转写、视频画面分析、总结与待办提取；写入系统提醒事项前始终由用户确认。
- **灵活的模型接入**：内置 Qwen3.5-2B 本地处理入口，模型按需下载；也可连接 LM Studio、Ollama 或云端服务，专业模式支持自定义 OpenAI 兼容接口。
- **视觉笔记**：支持全局截图、标注、OCR、图片笔记，以及基于视频关键帧的画面要点分析。
- **文件优先存储**：`~/Documents/Memozia/` 中的条目文件夹是权威数据源，SwiftData 用作索引，便于浏览、备份与恢复。
- **多语言界面**：界面语言可跟随系统，也可在「设置 → 关于」的 21 个选项中选择。转写和纪要语言在语音转写设置中选择。新用户默认进入普通模式，专业模式在「关于」中开启。

### 多语言支持现状

- **界面本地化**：应用提供 [21 个界面语言选项](../Memozia/Models/EntryLanguageOptions.swift)。String Catalog 管理简体中文原文和其余 20 个语言版本的译文。构建前可运行 `Scripts/check_l10n.py` 检查缺失的翻译。
- **语音转写**：Whisper 模式提供自动检测及 21 个显式语言选项，并支持中英混合内容。macOS 系统语音识别会根据所选语言与本机可用的系统语言模型工作，实际可用范围由 macOS 决定。
- **中文处理**：选择简体或繁体中文会决定转写后的繁简归一方向，随后再应用自定义词典纠正；不会改写既有历史转写。
- **OCR 语言**：本地 Vision OCR 按“当前转写语言 → 应用界面语言 → 系统首选语言”的顺序选择候选，并自动回退到系统实际支持的识别语言。
- **当前边界**：阿拉伯语已包含本地化与 RTL 适配代码，但完整 RTL、键盘导航及无障碍体验仍需在发布前进行界面验证。

### 数据存储与外部传输

- 录音、转写、总结、截图和模型默认保存在本机；转写、总结和待办等文本产物使用应用的加密存储路径。
- 选择云端语音转写时会上传音频；选择远端 LLM 或多模态模型时，会按请求需要发送文本、图片或视频关键帧。
- 云端文本请求可使用本地 PII 脱敏与结果还原；该文本脱敏不适用于图片或视频帧。
- API Key 与加密密钥存放在 macOS Keychain 中，不写入普通偏好设置或项目文件。
- 请勿在公开 issue 中提交会议内容、API Key、原始崩溃报告或其他敏感数据。安全问题请按[安全政策](../SECURITY.md)私下报告。

### 项目导航

- `project.yml`：XcodeGen 工程定义与依赖配置
- `Memozia/Models/`：持久化模型与文件布局
- `Memozia/Services/`：音频、转写、LLM、截图、同步与安全服务
- `Memozia/ViewModels/`、`Memozia/Views/`：业务编排与 SwiftUI 界面
- `MemoziaTests/`：Swift Testing 单元测试
- [产品需求](../PRD.md) · [开发实践](../DEVELOPMENT_GUIDE.md) · [项目 Wiki](wiki/Home.md) · [发布检查](RELEASE_CHECKLIST.md)

### 许可证

Memozia 源代码以 [MIT License](../LICENSE) 发布。第三方依赖、词典及用户另行下载的模型适用各自的许可证，详见[第三方声明](../THIRD_PARTY_NOTICES.md)。MIT 许可证不自动授予 Memozia 名称、图标或其他商标的使用权。

## 繁體中文

Memozia（聞墨集）是一款支援全流程本機處理的多語言原生 macOS 會議助理，使用 SwiftUI 建置。它將會議錄音、音訊與影片匯入、本機轉錄、講者分離、AI 摘要、可編輯待辦事項、螢幕截圖與圖片筆記整合成可復原的工作流程。

本專案僅支援 macOS 15 或以上版本，不包含 iOS App 或分享延伸功能。

### 核心功能

- **可靠錄製**：同時錄製麥克風與系統音訊，透過分段寫入、當機復原與磁碟空間保護，降低長時間會議的資料遺失風險。
- **本機語音智慧**：macOS 26 以上可使用系統語音辨識，也支援 WhisperKit；使用 sherpa-onnx 進行講者分離。專業模式提供聲紋辨識與自訂詞典，中文轉錄支援繁簡正規化。
- **從記錄到行動**：透過全域處理佇列依序執行轉錄、影片畫面分析、摘要與待辦事項擷取；寫入系統「提醒事項」前一律由使用者確認。
- **彈性的模型連線**：內建 Qwen3.5-2B 本機處理入口，模型按需下載；也可連接 LM Studio、Ollama 或雲端服務，專業模式支援自訂 OpenAI 相容介面。
- **視覺筆記**：支援全域截圖、標註、OCR、圖片筆記，以及根據影片關鍵影格產生畫面重點。
- **檔案優先儲存**：`~/Documents/Memozia/` 中的項目資料夾是權威資料來源，SwiftData 作為索引，方便瀏覽、備份與復原。
- **多語言介面**：介面語言可跟隨系統，也可在「設定 → 關於」的 21 個選項中選擇。轉錄與摘要語言在語音設定中選擇。新使用者預設進入普通模式，專業模式在「關於」中啟用。

### 設計致謝

特別感謝 DickWu 開發的 [Apple Design Skill](https://github.com/dickwu/apple-design-skill)，讓我們在依照 Apple《人機介面指南》檢視 Memozia 的 macOS 介面時有所參考。

### 多語言支援現況

- **介面本地化**：應用程式提供 [21 個介面語言選項](../Memozia/Models/EntryLanguageOptions.swift)。String Catalog 管理簡體中文原文與其餘 20 個語言版本的譯文。建置前可執行 `Scripts/check_l10n.py` 檢查缺漏的翻譯。
- **語音轉錄**：Whisper 模式提供自動偵測及 21 個明確語言選項，並支援中英混合內容。macOS 系統語音辨識會依所選語言與本機可用的系統語言模型運作，實際可用範圍由 macOS 決定。
- **中文處理**：選擇簡體或繁體中文會決定轉錄後的繁簡正規化方向，之後再套用自訂詞典校正；不會回溯修改既有轉錄。
- **OCR 語言**：本機 Vision OCR 依「目前轉錄語言 → App 介面語言 → 系統偏好語言」選擇候選，並自動回退至系統實際支援的辨識語言。
- **目前界線**：阿拉伯文已包含本地化與 RTL 適配程式碼，但完整 RTL、鍵盤導覽及無障礙體驗仍須在發佈前進行介面驗證。

### 資料儲存與外部傳輸

- 錄音、轉錄、摘要、截圖與模型預設保存在本機；轉錄、摘要與待辦事項等文字產物使用 App 的加密儲存流程。
- 選擇雲端語音轉錄時會上傳音訊；選擇遠端 LLM 或多模態模型時，會依請求需要傳送文字、圖片或影片關鍵影格。
- 雲端文字請求可使用本機 PII 去識別化與結果還原；此文字去識別化不適用於圖片或影片影格。
- API Key 與加密金鑰儲存在 macOS Keychain，不會寫入一般偏好設定或專案檔案。
- 請勿在公開 issue 中提交會議內容、API Key、原始當機報告或其他敏感資料。安全問題請依照[安全政策](../SECURITY.md)私下回報。

### 專案導覽

- `project.yml`：XcodeGen 專案定義與相依套件設定
- `Memozia/Models/`：持久化模型與檔案配置
- `Memozia/Services/`：音訊、轉錄、LLM、截圖、同步與安全服務
- `Memozia/ViewModels/`、`Memozia/Views/`：業務流程協調與 SwiftUI 介面
- `MemoziaTests/`：Swift Testing 單元測試
- [產品需求](../PRD.md) · [開發實務](../DEVELOPMENT_GUIDE.md) · [專案 Wiki](wiki/zh-Hant/Home.md) · [發佈檢查](RELEASE_CHECKLIST.md)

### 授權條款

Memozia 原始碼依 [MIT License](../LICENSE) 發佈。第三方相依套件、詞典與使用者另行下載的模型各自適用其授權條款，詳見[第三方聲明](../THIRD_PARTY_NOTICES.md)。MIT License 不會自動授予 Memozia 名稱、圖示或其他商標的使用權。

## English

Memozia is a multilingual, native macOS meeting assistant built with SwiftUI and designed to support an end-to-end local workflow. It brings meeting recording, audio and video import, local transcription, speaker diarization, AI summaries, editable action items, screenshots, and image notes into one recoverable workflow.

The project supports macOS 15 and later only. It does not include an iOS app or share extension.

### Highlights

- **Reliable capture**: Record microphone and system audio together, with segmented writes, crash recovery, and disk-space safeguards for long meetings.
- **On-device speech intelligence**: Use system speech recognition on macOS 26+ or WhisperKit, with sherpa-onnx for speaker diarization and Chinese script normalization for Chinese transcripts. Pro mode adds voiceprints and custom dictionaries.
- **From notes to action**: Run transcription, video analysis, summarization, and action-item extraction through a global processing queue. Writing to Reminders always requires user confirmation.
- **Flexible model connections**: Run the built-in Qwen3.5-2B locally after downloading its model, connect LM Studio or Ollama, or choose a cloud provider. Pro mode also supports custom OpenAI-compatible endpoints.
- **Visual notes**: Capture and annotate the screen, run OCR, create image notes, and analyze video keyframes for visual highlights.
- **File-first storage**: Entry folders under `~/Documents/Memozia/` are the source of truth; SwiftData serves as an index for browsing, backup, and recovery.
- **Multilingual interface**: Choose from 21 interface locales or follow the system language in Settings → About. Set transcription and summary languages in the speech settings. New users start in Normal mode; Pro mode is enabled in About.

### Multilingual Support Today

- **Interface localization**: The [21 interface locales](../Memozia/Models/EntryLanguageOptions.swift) include Simplified Chinese, the source language, and 20 target locales. String Catalog manages user-facing text. Run `Scripts/check_l10n.py` to check for missing translations before distribution.
- **Speech transcription**: Whisper modes provide automatic detection plus 21 explicit language choices and support mixed Chinese-English content. macOS system transcription uses the selected language and locally available system language models, so actual availability depends on macOS.
- **Chinese normalization**: Selecting Simplified or Traditional Chinese controls post-transcription script normalization before custom dictionary correction. Existing transcripts are not rewritten retroactively.
- **OCR languages**: On-device Vision OCR selects candidates in the order “recording language → app language → system preferences” and falls back to languages actually supported by the system.
- **Current boundary**: Arabic localization and RTL-aware code are present, but complete RTL, keyboard-navigation, and accessibility behavior still require UI validation before release.

### Data Storage and External Transfers

- Recordings, transcripts, summaries, screenshots, and models are stored locally by default. Text artifacts such as transcripts, summaries, and action items use the app's encrypted persistence paths.
- Cloud speech transcription uploads audio. A remote LLM or multimodal model receives the text, images, or video keyframes required for the selected request.
- Cloud text requests can use local PII scrubbing and result restoration. This text scrubbing does not apply to images or video frames.
- API keys and encryption keys are stored in the macOS Keychain, not in ordinary preferences or project files.
- Do not post meeting content, API keys, original crash reports, or other sensitive data in public issues. Report security concerns privately according to the [Security Policy](../SECURITY.md).

### Project Map

- `project.yml`: XcodeGen project definition and dependency configuration
- `Memozia/Models/`: persistence models and file layout
- `Memozia/Services/`: audio, transcription, LLM, screenshot, sync, and security services
- `Memozia/ViewModels/`, `Memozia/Views/`: business orchestration and SwiftUI interface
- `MemoziaTests/`: Swift Testing unit tests
- [Product Requirements](../PRD.md) · [Development Guide](../DEVELOPMENT_GUIDE.md) · [Project Wiki](wiki/en/Home.md) · [Release Checklist](RELEASE_CHECKLIST.md)

### License

Memozia source code is released under the [MIT License](../LICENSE). Third-party dependencies, dictionaries, and separately downloaded models remain subject to their respective licenses; see [Third-Party Notices](../THIRD_PARTY_NOTICES.md). The MIT License does not grant permission to use the Memozia name, icon, or other trademarks.

## Español

Memozia es un asistente de reuniones multilingüe y nativo para macOS, desarrollado con SwiftUI y compatible con un flujo completamente local. Reúne la grabación de reuniones, la importación de audio y vídeo, la transcripción local, la separación de hablantes, los resúmenes con IA, las tareas editables, las capturas de pantalla y las notas con imágenes en un único flujo recuperable.

El proyecto solo es compatible con macOS 15 o posterior. No incluye una aplicación para iOS ni una extensión para compartir.

### Funciones principales

- **Captura fiable**: graba a la vez el micrófono y el audio del sistema, con escritura por segmentos, recuperación tras fallos y protección del espacio en disco para reuniones largas.
- **Procesamiento de voz en el dispositivo**: usa el reconocimiento del sistema en macOS 26 o posterior, o WhisperKit, con separación de hablantes mediante sherpa-onnx y normalización de caracteres chinos. El modo profesional añade huellas de voz y diccionarios personalizados.
- **De las notas a la acción**: ejecuta la transcripción, el análisis de vídeo, el resumen y la extracción de tareas mediante una cola global. Escribir en Recordatorios siempre requiere la confirmación del usuario.
- **Conexiones flexibles con modelos**: ejecuta el Qwen3.5-2B integrado tras descargar su modelo, conecta LM Studio u Ollama, o elige un proveedor en la nube. El modo profesional admite endpoints personalizados compatibles con OpenAI.
- **Notas visuales**: captura y anota la pantalla, ejecuta OCR, crea notas con imágenes y analiza fotogramas clave de vídeo.
- **Almacenamiento basado en archivos**: las carpetas de `~/Documents/Memozia/` son la fuente de verdad; SwiftData funciona como índice para facilitar la consulta, la copia de seguridad y la recuperación.
- **Interfaz multilingüe**: ofrece 21 configuraciones regionales; elige el idioma o sigue el del sistema en Ajustes → Acerca de. Los idiomas de transcripción y resumen se eligen en los ajustes de voz. Los nuevos usuarios empiezan en modo normal; el modo profesional se activa en Acerca de.

### Estado actual del soporte multilingüe

- **Localización de la interfaz**: la aplicación ofrece [21 opciones de idioma y región](../Memozia/Models/EntryLanguageOptions.swift). String Catalog gestiona los textos originales en chino simplificado y las traducciones para las otras 20 opciones. Ejecuta `Scripts/check_l10n.py` para detectar traducciones pendientes antes de distribuir la aplicación.
- **Transcripción de voz**: los modos Whisper ofrecen detección automática y 21 opciones de idioma explícitas, además de admitir contenido mixto en chino e inglés. La transcripción del sistema macOS utiliza el idioma elegido y los modelos instalados localmente, por lo que la disponibilidad real depende de macOS.
- **Normalización del chino**: elegir chino simplificado o tradicional determina la conversión posterior a la transcripción antes de aplicar las correcciones del diccionario personalizado. Las transcripciones existentes no se modifican de forma retroactiva.
- **Idiomas de OCR**: Vision OCR selecciona los candidatos en el orden «idioma de la grabación → idioma de la aplicación → preferencias del sistema» y recurre a los idiomas que el sistema admite realmente.
- **Límite actual**: existen localización en árabe y código adaptado a RTL, pero el comportamiento completo de RTL, navegación por teclado y accesibilidad todavía requiere validación visual antes de cada versión.

### Almacenamiento de datos y transferencias externas

- Las grabaciones, transcripciones, resúmenes, capturas y modelos se guardan localmente de forma predeterminada. Los artefactos de texto, como transcripciones, resúmenes y tareas, utilizan las rutas de persistencia cifrada de la aplicación.
- La transcripción de voz en la nube sube el audio. Un LLM remoto o un modelo multimodal recibe el texto, las imágenes o los fotogramas clave necesarios para la solicitud elegida.
- En las solicitudes de texto en la nube, la aplicación puede ocultar datos personales localmente y restaurarlos en la respuesta. Esta protección se limita al texto y no se aplica al audio, las imágenes ni los fotogramas de vídeo.
- Las claves de API y de cifrado se guardan en el Llavero de macOS, no en preferencias comunes ni en archivos del proyecto.
- No publiques contenido de reuniones, claves de API, informes de fallos originales ni otros datos sensibles en incidencias públicas. Comunica los problemas de seguridad de forma privada según la [política de seguridad](../SECURITY.md).

### Mapa del proyecto

- `project.yml`: definición del proyecto XcodeGen y configuración de dependencias
- `Memozia/Models/`: modelos de persistencia y estructura de archivos
- `Memozia/Services/`: servicios de audio, transcripción, LLM, capturas, sincronización y seguridad
- `Memozia/ViewModels/`, `Memozia/Views/`: coordinación de la lógica e interfaz SwiftUI
- `MemoziaTests/`: pruebas unitarias con Swift Testing
- [Requisitos del producto](../PRD.md) · [Guía de desarrollo](../DEVELOPMENT_GUIDE.md) · [Wiki del proyecto](wiki/en/Home.md) · [Lista de publicación](RELEASE_CHECKLIST.md)

### Licencia

El código fuente de Memozia se publica bajo la [licencia MIT](../LICENSE). Las dependencias de terceros, los diccionarios y los modelos descargados por separado conservan sus propias licencias; consulta los [avisos de terceros](../THIRD_PARTY_NOTICES.md). La licencia MIT no concede permiso para utilizar el nombre, el icono ni otras marcas de Memozia.

## Français

Memozia est un assistant de réunion multilingue et natif pour macOS, développé avec SwiftUI et conçu pour prendre en charge un flux de travail entièrement local. Il réunit l’enregistrement de réunions, l’importation audio et vidéo, la transcription locale, la séparation des locuteurs, les résumés par IA, les tâches modifiables, les captures d’écran et les notes illustrées dans un flux de travail récupérable.

Le projet prend uniquement en charge macOS 15 ou version ultérieure. Il ne comprend ni application iOS ni extension de partage.

### Fonctionnalités principales

- **Capture fiable** : enregistre simultanément le microphone et l’audio système, avec écriture segmentée, récupération après incident et protection de l’espace disque pour les longues réunions.
- **Traitement vocal sur l’appareil** : utilise la reconnaissance du système à partir de macOS 26 ou WhisperKit, avec séparation des intervenants par sherpa-onnx et normalisation des caractères chinois. Le mode pro ajoute les empreintes vocales et les dictionnaires personnalisés.
- **Des notes à l’action** : exécute la transcription, l’analyse vidéo, la synthèse et l’extraction des tâches via une file de traitement globale. L’écriture dans Rappels nécessite toujours la confirmation de l’utilisateur.
- **Connexion flexible aux modèles** : exécute Qwen3.5-2B intégré après téléchargement du modèle, connecte LM Studio ou Ollama, ou utilise un fournisseur cloud. Le mode pro accepte aussi des points de terminaison personnalisés compatibles avec OpenAI.
- **Notes visuelles** : capture et annote l’écran, effectue l’OCR, crée des notes illustrées et analyse les images clés des vidéos.
- **Stockage fondé sur les fichiers** : les dossiers sous `~/Documents/Memozia/` constituent la source de vérité ; SwiftData sert d’index pour la consultation, la sauvegarde et la récupération.
- **Interface multilingue** : propose 21 paramètres régionaux, à choisir dans Réglages → À propos, ou suit la langue du système. Les langues de transcription et de résumé se règlent dans les paramètres vocaux. Les nouveaux utilisateurs commencent en mode normal ; le mode pro s’active dans À propos.

### État actuel de la prise en charge multilingue

- **Localisation de l’interface** : l’application propose [21 options de langue et de région](../Memozia/Models/EntryLanguageOptions.swift). String Catalog regroupe les textes d’origine en chinois simplifié et leurs traductions pour les 20 autres options. Exécutez `Scripts/check_l10n.py` pour repérer les traductions manquantes avant toute distribution.
- **Transcription vocale** : les modes Whisper proposent la détection automatique et 21 choix de langue explicites, tout en prenant en charge les contenus mêlant chinois et anglais. La transcription système de macOS utilise la langue choisie et les modèles linguistiques disponibles localement ; sa disponibilité réelle dépend donc de macOS.
- **Normalisation du chinois** : le choix du chinois simplifié ou traditionnel détermine la conversion appliquée après la transcription, avant les corrections du dictionnaire personnalisé. Les transcriptions existantes ne sont pas réécrites rétroactivement.
- **Langues de l’OCR** : Vision OCR sélectionne les langues candidates dans l’ordre « langue de l’enregistrement → langue de l’application → préférences système », puis se rabat sur les langues réellement prises en charge par le système.
- **Limite actuelle** : la localisation arabe et le code adapté au RTL sont présents, mais le comportement complet du RTL, de la navigation au clavier et de l’accessibilité doit encore être validé dans l’interface avant publication.

### Stockage des données et transferts externes

- Les enregistrements, transcriptions, résumés, captures d’écran et modèles sont conservés localement par défaut. Les contenus textuels tels que les transcriptions, résumés et tâches utilisent les chemins de stockage chiffré de l’application.
- La transcription vocale dans le cloud envoie l’audio. Un LLM distant ou un modèle multimodal reçoit le texte, les images ou les images clés nécessaires à la requête sélectionnée.
- Les requêtes textuelles envoyées dans le cloud peuvent appliquer localement une pseudonymisation des données personnelles, puis restaurer le résultat. Cette protection textuelle ne s’applique pas aux images ni aux images vidéo.
- Les clés d’API et de chiffrement sont stockées dans le Trousseau macOS, et non dans les préférences ordinaires ou les fichiers du projet.
- Ne publiez pas de contenu de réunion, de clés d’API, de rapports d’incident originaux ni d’autres données sensibles dans les issues publiques. Signalez les problèmes de sécurité de manière privée conformément à la [politique de sécurité](../SECURITY.md).

### Structure du projet

- `project.yml` : définition du projet XcodeGen et configuration des dépendances
- `Memozia/Models/` : modèles de persistance et organisation des fichiers
- `Memozia/Services/` : services audio, transcription, LLM, capture d’écran, synchronisation et sécurité
- `Memozia/ViewModels/`, `Memozia/Views/` : orchestration métier et interface SwiftUI
- `MemoziaTests/` : tests unitaires avec Swift Testing
- [Exigences produit](../PRD.md) · [Guide de développement](../DEVELOPMENT_GUIDE.md) · [Wiki du projet](wiki/en/Home.md) · [Liste de vérification avant publication](RELEASE_CHECKLIST.md)

### Licence

Le code source de Memozia est publié sous [licence MIT](../LICENSE). Les dépendances tierces, les dictionnaires et les modèles téléchargés séparément restent soumis à leurs licences respectives ; consultez les [mentions relatives aux tiers](../THIRD_PARTY_NOTICES.md). La licence MIT n’accorde aucun droit d’utiliser le nom, l’icône ou les autres marques de Memozia.
