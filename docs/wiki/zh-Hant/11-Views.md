# 11 · 檢視層

[← 返回首頁](Home.md) · 原始碼目錄：[Memozia/Views](../../../Memozia/Views)

SwiftUI 檢視層，NavigationSplitView 雙欄佈局。`@Observable` VM + SwiftData `@Query` 驅動。

應用內品牌標題透過 `Localizable.xcstrings` 本地化：簡體中文顯示 `Memozia · 闻墨集`，繁體中文顯示 `Memozia · 聞墨集`，其他語言僅顯示 `Memozia`。設定「關於」的中文副標題也僅在中文介面顯示；Finder、Dock 與應用檔名仍統一為 `Memozia`。

## 1. 檢視清單

| 檢視 | 職責 |
|------|------|
| [RootView](../../../Memozia/Views/RootView.swift) | 主樞紐：佈局、通知監聽、匯入、彈窗層、生命週期任務 |
| [RecordingListView](../../../Memozia/Views/RecordingListView.swift) | 側邊欄：錄音+筆記合併列表、媒體匯入入口（「捕獲」工具欄按鈕僅專業模式） |
| [RecordingDetailView](../../../Memozia/Views/RecordingDetailView.swift) | 詳情：播放器 + 轉寫/畫面（僅**專業模式**的影片條目）/總結 Tab（順序即影片處理鏈路），頁簽下方共享 `LLMModelSelectorBar`（總結/畫面頁籤顯示） |
| [TranscriptView](../../../Memozia/Views/TranscriptView.swift) | 轉寫展示/編輯/搜尋 |
| [SummaryView](../../../Memozia/Views/SummaryView.swift) | 總結：會議/概要雙按鈕、流式渲染、待辦（模型選擇條已上提至詳情頁共享） |
| [VideoUnderstandingView](../../../Memozia/Views/VideoUnderstandingView.swift) | 影片播放、視覺分析、關鍵幀時間軸與跳轉 |
| [QuickNoteDetailView](../../../Memozia/Views/QuickNoteDetailView.swift) | 快捷筆記詳情 |
| [SettingsView](../../../Memozia/Views/SettingsView.swift) | 設定中心（含隱私政策詳情與同意管理入口） |
| [MarkdownView](../../../Memozia/Views/MarkdownView.swift) | 自定義塊級 Markdown 渲染器 |
| [TextFindReplace](../../../Memozia/Views/TextFindReplace.swift) | 查詢替換元件 |
| [HelpView](../../../Memozia/Views/HelpView.swift) | 內建幫助文件 |
| [OnboardingView](../../../Memozia/Views/OnboardingView.swift) | 按體驗模式介紹功能；模型在實際使用時按需準備 |
| [PrivacyConsentView](../../../Memozia/Views/PrivacyConsentView.swift) | 隱私政策同意（正文來自 `MemoziaPrivacyPolicy`，含聲紋單獨同意） |
| [PrivacyPolicyDetailView](../../../Memozia/Views/Settings/PrivacyPolicyDetailView.swift) | 設定內的完整協議與同意管理（聲紋單獨同意、撤回總體同意） |
| [QueuePanelView](../../../Memozia/Views/QueuePanelView.swift) | 全域性處理佇列面板（`QueueToolbarButton` 工具欄入口 + 面板本體，含「處理中 / 排隊中 / 最近失敗」三區，見 [02-整體架構](02-Architecture.md) §3.4） |
| [OneClickPreviewView](../../../Memozia/Views/OneClickPreviewView.swift) | 一鍵處理預覽（`OneClickPlan` 計劃模型 + 預覽檢視：將執行 / 將跳過 / 重新轉寫開關 / 雲端資料範圍，見 [02-整體架構](02-Architecture.md) §3.4） |
| Screenshot/[OverlayAnnotationView](../../../Memozia/Views/Screenshot/OverlayAnnotationView.swift) | 截圖示註畫布（見 [07-截圖與OCR](07-Screenshots-and-OCR.md)） |
| Screenshot/[ScreenshotOverlayController](../../../Memozia/Views/Screenshot/ScreenshotOverlayController.swift) | 截圖會話控制器（同上） |

## 2. RootView — 主樞紐

### 2.1 結構（分層計算屬性防型別檢查超時）

```
body = dialogLayers                      // 彈窗/確認/匯出/分享
  .overlay(progressOverlay)              // 錄音中/匯入中的底部進度條
  .modifier(ExportModifiers)             // 轉寫/總結匯出（.md + .pdf）+ 錄音分享
  .modifier(LifecycleTasksModifier)      // 啟動任務鏈（序列）
```

內部分三層：`observerLayers`（NavigationSplitView + onReceive 通知監聽 + onAppear 首屏）→ `sheetAndAlertLayers`（Privacy/ReleaseHighlights/Settings/Help 彈窗 + 錯誤 alert）→ 對話方塊層。

### 2.2 關鍵機制

- **通知監聽**：選單欄錄音控制、錄音全域性熱鍵、截圖熱鍵/選單、截圖儲存入庫、截圖許可權/錯誤彈窗、設定/幫助/剪貼簿筆記（完整表見 [02-整體架構](02-Architecture.md) §6）
- **首屏門控**：`MemoziaPrivacyPolicy.needsConsent` 核對同意狀態與政策主版本。同意後可在空列表開始錄音、匯入檔案、新建筆記或開啟首次使用指引。普通模式首次錄音時選擇線上或面對面會議。
- **資料庫與新建筆記** 空庫和未選中條目時都顯示錄音、匯入和新建筆記。視窗變窄時，三個按鈕改為縱向排列。新建面板用 ⌘Return 儲存、Esc 取消。儲存失敗會在編輯器內顯示原因並保留草稿。編輯器為空時可從剪貼簿直接新建筆記。
- **側邊欄**：`RecordingListView` + 工具欄（開始/停止會議錄音、截圖〔僅專業模式〕）+ macOS 檔案拖拽匯入（`AudioImportValidator` 校驗）
- **詳情分流**：按選中項型別分流 `RecordingDetailView` / `QuickNoteDetailView`，注入轉寫/取消/LLM 配置/提醒列表等依賴
- **處理佇列接入**：主工具欄提供匯入與新建快捷筆記，收起側欄後仍可使用。右上角的 `refreshLibraryButton` 用於同步磁碟與資料庫，旁邊常駐 `QueueToolbarButton`（圖示隨狀態變化：有失敗任務顯示警示圖示，否則按是否有活動任務區分；點選彈出 `QueuePanelView`）。RootView 的私有 extension 只做排程——把「轉寫 / 總結 / 潤色標題 / 畫面分析 / 拆解待辦 / 一鍵處理」構造成 `TaskCenter` 的 Job/Step 投遞，每個 Step 呼叫既有 ViewModel 方法並更新模型上的 `ProcessingStatus` 欄位，並按上下文上報 `TaskErrorCode`（見 [02-整體架構](02-Architecture.md) §3.4）
- **一鍵處理三入口**：列表右鍵選單、錄音/錄屏詳情**播放區**按鈕、快捷筆記「拆解待辦」**旁**按鈕，均走 `presentOneClickPreview(_:)` → `OneClickPreviewView` 預覽 → `enqueueOneClick(_:plan:)` 入隊，鏈路為「轉寫（預設跳過已完成的，只有顯式勾選「重新轉寫」才重跑並先備份手動編輯）→ 畫面分析（錄屏 / 匯入影片）→ 總結 → 拆解待辦」；文字/圖片筆記無音軌，鏈路為「總結 → 拆解待辦」。錄音/錄屏預設會議總結，文字/圖片筆記按概要總結，**待辦只落盤不寫入提醒事項**。入隊後頂部橫幅提供「檢視佇列」入口（通知 `openTaskQueuePanel` 由工具欄按鈕響應）
- **`ListItem` 選中模型**：`.recording(AudioRecording)` / `.quickNote(QuickNote)` 聯合型別，支援 macOS List 多選（批次刪除/匯出）
- **匯出子選單**：轉寫與總結各自可匯出 `.md` 或 `.pdf`（另保留複製文字與匯出原始錄音）。`.pdf` 走 `MarkdownPDFRenderer` 後臺排版，排完再彈 `fileExporter`：排版不頂主執行緒，失敗也能在使用者選路徑前彈錯
- **合併錄音**：專業模式僅多選至少兩筆純錄音時顯示右鍵入口，混選影片或筆記不顯示。`RecordingMergeRequest` 固定確認文案，明確合併目標與刪除行為；執行時顯示進度、暫時禁用內容操作，完成後選中最新錄音。詳情播放器以音訊 URL 重建，原條目 ID 不變也能播放新檔案。
- **媒體清理**：專業模式在錄音詳情播放欄提供「清理錄音」、圖片詳情提供「清理圖片」，右鍵統一為「清理源件」。選單直接掛在持有選中繫結的 `RecordingListView` 的 List 上；右鍵命中已選條目時用完整選中集合，點選中範圍外的行則只作用於該行。`MediaCleanupRequest` 固定各類原始檔、數量、預計體積與不可撤銷後果，RootView 的提示框點選「確定」後才執行。結果用可滾動視窗列出全部失敗原因與無源件跳過數量，大批次顯示進度。清理後停止播放器、禁用重新轉寫、關閉原圖全屏預覽，保留圖片型別與 OCR 閱讀；條目和待辦不刪除。

## 3. RecordingListView — 側邊欄列表

| 能力 | 說明 |
|------|------|
| 主體佈局 | 原生 `.listStyle(.sidebar)` 列表支援多選。側欄理想寬度 320 pt，可在 240 至 400 pt 之間調整。 |
| 自定義搜尋框 | 頂部搜尋框只過濾側欄。⌘F 聚焦，Esc 先清空再退出。輸入後等待 300 ms 搜尋，清空時立即還原列表。進度和讀取異常在搜尋框附近顯示。macOS 26 起使用系統玻璃效果，舊系統或開啟減弱透明度、增強對比度時使用實色背景。 |
| 全文搜尋 | 每個側邊欄的 `FullTextSearch.Index` 在後臺上下文分批讀錄音、筆記及待辦。解密結果只在記憶體中快取，限額 24 MiB；轉寫版本、筆記/總結內容和待辦檔案變更決定是否重讀。結果保留可跳轉的錄音時間。 |
| 視窗標題 | `navigationTitle` 恢復為「Memozia · 聞墨集」 |
| 月份分組 | 按月分組展示，`expandedBinding` 控制摺疊/展開 |
| 列表重新整理 | 月份分組使用穩定的月份 key。增刪、重排或過濾改變有序條目 ID 時重建原生 List，清除舊行疊影；搜尋、選擇和月份摺疊狀態保存在 List 外。標題與狀態更新不觸發重建。 |
| 行元件 | 錄音和筆記共用 `LibraryEntryRow`，支援內聯重新命名和滑動刪除。`EntryIcon` 區分四種來源。`LibraryRowStatus` 優先顯示待轉寫、轉寫中或失敗，完成後顯示已拆待辦的數量或已總結狀態。待辦數表示已提取的總數。 |

## 4. RecordingDetailView — 錄音詳情

`EntryDetailTitle` 顯示條目標題並支援重新命名。下一行是播放按鈕、當前時間、進度條、總時長和「一鍵處理」。空間不足時「一鍵處理」移到下一行。播放狀態由 `AudioPlayerState` 管理。選擇「一鍵處理」後先在 `OneClickPreviewView` 預覽，確認後才入隊。

轉寫和總結分別由 `TranscriptView` 和 `SummaryView` 展示。專業模式下有原影片的條目還顯示「畫面」頁籤，見 `RecordingDetailView.availableTabs(experience:hasVideoAttachment:)`。專業模式在總結和畫面頁簽下方共用 `LLMModelSelectorBar`，改選後寫回全域性活動大模型配置。

播放進度條下方的 `WaveformStrip` 使用 `WaveformAnalyzer` 在本機提取的峰值，支援點選和拖動跳轉。分析中和讀取失敗分別顯示狀態，音訊原件缺失時不顯示聲波圖。

錄音儲存完成後，RootView 複用重新整理結果的非模態橫幅，按資訊/提醒顯示圖示，8 秒後收起；「檢視詳情」定位相應條目並展開 `captureReportSection`。錄音詳情從目錄中的 `capture_report.json` 恢復音軌中斷區間、恢復狀態與靜音證據；讀取失敗明確顯示，不能當成無異常。錄音中未恢復問題使用常駐橫幅及「檢查裝置」，實際儲存失敗保留錯誤對話方塊與 Finder 入口。

正常格式協商自動重試成功、且沒有采集影響記錄時，只收起恢復橫幅，不額外顯示“已恢復”提醒。停錄自動修復併成功合入的 PCM 分片透過報告的可選 `repairedSegments` 記錄，詳情顯示自動處理結果；它本身是資訊提示，不能抵消既有中斷或降級警告。舊報告缺少該欄位時仍可讀取。

## 5. TranscriptView — 轉寫檢視

| 能力 | 說明 |
|------|------|
| 展示/編輯切換 | `isEditing` 切換 Markdown 展示 / TextEditor 編輯；`transcriptVersion` 計數**驅動快取重建**（編輯儲存後 +1） |
| Markdown 渲染 | 展示段數、**搜尋高亮**（匹配片段渲染）、呼叫 MarkdownView |
| 底部操作欄 | 閱讀時可搜尋、轉寫、複製、編輯並按條件標記聲紋。Return 定位下一個匹配段落，Esc 清除搜尋。窄視窗中搜尋框與按鈕分行。編輯時提供查詢替換、取消和儲存。 |

## 6. SummaryView — 總結檢視

| 區域 | 說明 |
|------|------|
| 主體 | 流式輸出區 + 編輯模式 + 待辦列表 + sheet 彈窗（模型選擇條由詳情頁共享） |
| 流式渲染 | `StreamingMarkdownView` 最多每 200ms 合批，在後臺解析並展示 Markdown；切走時取消後臺解析，結束後切換正式展示 |
| 底部操作欄 | 普通模式提供生成總結，專業模式可分別生成會議總結和概要總結。窄視窗用不同圖示區分兩種模板。保留總結歷史、複製、編輯和拆解待辦等按狀態開放的操作。 |

## 7. VideoUnderstandingView — 影片理解

影片條目的獨立「畫面」頁由 `VideoUnderstandingView` 承擔：內嵌 `VideoPlayer`，手動觸發畫面分析，明確顯示“圖片理解/本地 OCR”路徑；快取關鍵幀橫向展示，點選後播放器精確跳轉。切換到該頁會暫停詳情頂部的音訊播放器，避免雙路同時播放。

## 8. QuickNoteDetailView — 快捷筆記詳情

筆記和錄音共用 `EntryDetailTitle`。標題下方是生成總結、拆解待辦和「一鍵處理」，只有「一鍵處理」使用突出樣式。它先展示 `OneClickPreviewView`，確認後按概要總結、拆解待辦的順序入隊。專業模式下，模型選擇器與處理按鈕按可用寬度分行，改選模型由 `SettingsViewModel.setActiveLLMConfig` 持久化，與設定頁和錄音詳情共用。

圖片預覽和全屏檢視透過 `NoteImageLoader` 在後臺按顯示畫素下采樣。記憶體快取按解碼後的位元組數計費，鍵包含檔案版本與目標尺寸；重新標註後重新整理原條目的影象。

「文字內容」使用 `MarkdownView` 渲染標題、列表、程式碼塊、引用、表格和行內格式，正文與總結使用相同的預設字號，保留正文中的單個換行。編輯和一鍵複製使用 Markdown 原文。

### 8.1 文字筆記轉語音

`QuickNoteDetailView` 的文字筆記僅在應用語言為簡體/繁體中文，或跟隨系統且系統第一首選語言為簡體/繁體中文時提供「轉為語音」入口；非中文隱藏入口，切換到非中文時關閉已開啟的面板並取消合成。`NoteSpeechAvailability` 優先使用顯式應用語言；跟隨系統時讀取系統全域性 `AppleLanguages`，避免應用覆蓋/語言快取影響判定，也不因第二首選語言含中文而開放。編輯正文/總結期間不可開啟。`NoteSpeechView` 與 `NoteSpeechViewModel` 使用開啟時的正文/總結快照，支援系統音色語言/地區、實際標註的性別、語速、前段試聽、播放和完整音訊匯出。性別未知的音色僅顯示名稱；缺少音色時引導在系統設定下載後重新整理。面板關閉即取消當前任務並清理暫存音訊，不自動建立錄音條目，也不放入後臺續跑佇列。

`SpeechTextPreparer` 複用 `TranscriptMarkdownBuilder`，整理標題、連結名、列表、引用與表格，跳過程式碼塊/圖片；長文優先按句末分段，保留字元順序。`NativeSpeechService` 序列呼叫 `AVSpeechSynthesizer.write`，音訊回撥透過鎖保護的 `SpeechAudioSink` 寫入 WAV，不繼承 MainActor 隔離。取消封住寫入並恢復等待方，30 秒無回撥看門狗處理掛起，塊令牌忽略遲到結果。`SpeechAudioEncoder` 在獨立 actor 流式編碼 M4A；MP3 按系統編碼能力開放，當前未附帶第三方編碼器。AAC 由系統選擇與音色取樣率匹配的位元速率。

音訊寫入許可權為僅當前使用者的獨立臨時目錄；不進入條目掃描或錄音恢復。匯出使用儲存面板，在目標目錄暫存後原子替換；取消/失敗不覆蓋舊檔案。轉語音相關文案在 `Localizable.xcstrings` 提供全部 21 種支援語言（與 `project.yml` 的 `knownRegions` 一致）。迴歸測試見 `NoteSpeechTests.swift`。

## 9. SettingsView — 設定中心

### 9.1 佈局

sidebar（分組列表，頂部帶「設定與命令」搜尋框）+ detail（分組表單）。

側邊欄搜尋（`.searchable`）同時過濾設定頁名稱與應用命令：命令結果的名稱與**當前快捷鍵**取自 `AppCommandCatalog`（與選單欄、應用選單、幫助頁同一份描述），點選後跳到該命令對應的 `settingsDestination` 設定頁；沒有對應設定項的命令（如 ⌘N 新建筆記）只作名稱與快捷鍵展示。

`SettingsView` 透過 `AppExperienceStore` 切換兩套資訊密度：普通模式只顯示語音轉寫元件準備、智慧服務連線、會議場景、熱鍵、資料狀態和關於；專業模式顯示全部引擎、模型、捕獲、熱鍵、待辦、詞典、聲紋和儲存控制。模式開關位於“關於”，切換後當前不可見的設定頁會自動回到首個可見分組。

### 9.2 設定分組

| 分組 | 內容 |
|------|------|
| stt 語音轉寫 | 引擎模式、本地模型管理（下載/選擇資料夾）、雲端 API 配置、語言；本地模型下載經處理佇列（`TaskCenter.whisperDownloadJob`），可在佇列面板暫停 / 繼續（斷點續傳） |
| llm 大模型 | 多套配置 CRUD（name/baseURL/model/apiKey/isLocal/supportsVision）、連線測試 |
| recording 錄音 | 來源（mic/systemAudio/mixed）、輸入裝置與「錄音開始時靜音麥克風」（見 [04 音訊採集](04-Audio-Capture.md) §2）、磁碟空間、靜音提示選項 |
| screenshot 捕獲 | 螢幕錄製許可權、預設捕獲模式、錄屏偏好（熱鍵已遷出，見下） |
| hotkeys 熱鍵 | **全域性熱鍵錄製**（錄音 / 截圖 / 全屏直拍）、註冊失敗狀態、`⌃⌘R` 衝突回退說明；兩種模式均可見（普通模式隱藏「全屏直拍熱鍵」行） |
| todo 待辦 | 預設提醒事項列表、提前提醒量 |
| dictionary 詞典 | 詞條視覺化管理（新建/編輯/刪除）、**從聲紋同步**、**更新去標識化**（PIIScanService） |
| voiceprints 聲紋 | 聲紋庫管理（檢視/刪除） |
| data 資料 | 儲存目錄、磁碟同步；iCloud 同步當前未啟用（無狀態入口） |
| about 關於 | 版本、隱私政策與同意管理、開源許可、使用者反饋，以及配置更新源後顯示的更新控制 |

「使用者反饋」優先列出郵件客戶端，也可選擇已註冊處理郵件連結的瀏覽器。使用者在所選應用中審閱草稿並確認傳送。反饋表單保留到手動關閉，方便更換客戶端重試。[FeedbackView](../../../Memozia/Views/Settings/FeedbackView.swift) · [MemoziaContact](../../../Memozia/Services/MemoziaContact.swift)

轉寫語言、中文字形與紀要語言統一在「設定 → 語音轉寫 → 語言設定」調整，普通與專業模式共用。詳情頁與一鍵處理預覽不再提供條目語言選項；新任務快照全域設定，舊任務保留已儲存的選擇。舊 `languages.json` 僅供歸檔，不再覆蓋處理語言。

### 9.3 普通模式的漸進披露

- 錄音設定用“線上會議 / 面對面會議”對映採集源，不顯示軌道、裝置和靜音策略。
- 總結只提供一個自動生成入口；模型選擇、會議/概要模板指定、高階編輯和待辦結構維護僅在 Pro 顯示。
- 已有影片畫面要點在普通模式仍可閱讀，但不能新建/重新分析或清理原始影片，避免切換模式造成使用者感知的資料丟失。
- 列表在普通模式收斂為單選，不顯示批次、隱藏與標題潤色入口；專業模式恢復原有多選與上下文選單。

## 10. MarkdownView — Markdown 渲染器

介面與 `MarkdownPDFRenderer` 共用 `TranscriptMarkdownBuilder.parseBlocks` 和 `TranscriptBlock`，避免閱讀與匯出使用不同的塊級語法。支援 H1–H6 與 Setext 標題、段落軟換行/顯式換行、帶縮排層級和勾選狀態的列表、反引號/波浪號圍欄、巢狀引用、分隔線及管道表格。表格要求表頭後有列數匹配的分隔行，外圍豎線可省略，保留空單元格、轉義豎線和列對齊；短行補空單元格，超出表頭的單元格忽略。

`MarkdownView` 用原生 Grid 展示表格，長單元格換行、寬表格橫向滾動。標題、段落、列表與單元格的行內格式統一使用 `AttributedString(markdown:options:.inlineOnlyPreservingWhitespace)`；程式碼保留字面內容。搜尋高亮也適用於標題、程式碼和單元格。`TranscriptCache` 提供後臺預解析的轉寫塊；其他靜態文字使用有容量和位元組上限的多篇 LRU 快取。

`StreamingMarkdownView` 用於錄音和快捷筆記總結，後臺合批解析後更新介面，不逐 token 在主執行緒解析全文。PDF 逐格排版並繪製邊框，跨頁重複普通表頭，超長單元格分段續頁；巨大表頭自身需要分頁時不重複。PDF 行內樣式仍由 CoreText 匯出實現負責（刪除線只去標記），不承諾完整 CommonMark/GFM、HTML、公式或圖片渲染。

相關回歸用例位於 `MarkdownPDFRendererTests.swift`（含共用解析器、表格分頁與長單元格測試）。

## 11. HelpView / OnboardingView / PrivacyConsentView

- **HelpView**：按本地化標題和正文搜尋，結合體驗模式、介面語言和實際快捷鍵顯示可用操作。錄音問題顯示當前會議場景及系統許可權入口，紀要問題顯示活動模型和設定入口。
- **OnboardingView**：透過 macOS「幫助 → 首次使用指引」開啟獨立視窗，可隨時重讀或關閉。普通模式與專業模式使用各自的教程。主/次版本升級只展示與當前版本、模式匹配的 `ReleaseHighlightsView`。
- **PrivacyConsentView**：首啟隱私同意（資料收集、許可權用途、傳輸、本地儲存、螢幕共享說明、使用者權利、第三方服務約束；`interactiveDismissDisabled` 強制選擇）

## 12. iOS 分享擴充套件（已下線）

工程原有一個 iOS Share Extension（`MemoziaShareExtension/ShareExtensionView.swift`）與 `ShareSheet`（iOS 匯出分享），**已隨 iOS 支援取消一併刪除**：不要新增 iOS 檢視或分享擴充套件分支。
