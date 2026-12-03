# 13 · 構建與執行

[← 返回首頁](Home.md)

## 1. 工程與環境

內建 Qwen3.5-2B 的 MLX 依賴需要 Xcode 的 Metal Toolchain。若編譯器報告缺少該元件，在 Xcode 的 Settings → Components 安裝，或使用 xcodebuild -downloadComponent MetalToolchain 下載。應用使用者無需安裝開發工具。

MLXSwiftLM 從倉庫的 `Vendor/mlx-swift-lm` 作為本地 SPM 包載入。該副本固定上游提交，已移除未使用的 Hugging Face 宏整合，構建和編輯器檢查均保留 Xcode 的宏授權校驗。更新此依賴後重新生成工程並解析依賴，核對 `Package.resolved` 中其餘遠端依賴的鎖定資訊。

[project.yml](../../../project.yml) 是 XcodeGen 配置源：`deploymentTarget`、`SWIFT_VERSION`、`xcodeVersion`、targets、簽名與依賴均以它為準。
當前宣告 macOS 15 最低部署、Swift 6 語言模式和 Xcode 27 工程版本；構建工具鏈還需包含原始碼引用的新 SDK API。
最低應用執行版本不等於開發機最低版本；不要沿用舊文件“macOS 13 + Xcode 16 即可構建”的假設。

`Memozia`、`MemoziaTests`（Swift Testing 單元測試）與 `MemoziaUITests`（XCUITest）均為 macOS target（工程已取消 iOS 支援，iOS 分享擴充套件 target 與相關程式碼已刪除）。

### 應用顯示名稱

應用檔名與系統顯示名統一為英文 `Memozia`。`project.yml` 的 `PRODUCT_NAME`、`INFOPLIST_KEY_CFBundleDisplayName` 與 `InfoPlist.xcstrings` 的 `CFBundleName` / `CFBundleDisplayName` 必須一致；不能讓簡體或繁體本地化把 Finder、Dock 名稱覆蓋為其他品牌名。打包後檢查最終 `.app` 的基礎 Info.plist 及各語言 InfoPlist.strings，而不只核對原始碼配置。


## 2. 構建與測試命令

在專案目錄執行；若 Xcode 安裝位置不同，替換 `DEVELOPER_DIR`。這也避免 `xcode-select` 指向 Command Line Tools 時找不到完整 SDK。

```sh
# 首次生成，或源文件增删、依赖/工程配置变化后运行；仅改文档不用执行
xcodegen generate

# macOS Debug
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Memozia.xcodeproj -scheme Memozia -configuration Debug -destination 'platform=macOS' build

# Swift Testing（单元测试；UI 测试需 GUI 会话与辅助功能授权，见 §5）
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Memozia.xcodeproj -scheme Memozia -configuration Debug -destination 'platform=macOS' test -only-testing:MemoziaTests

# XCUITest（冒烟 + 无障碍审计 + 多语言/RTL/伪本地化截图基线）
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Memozia.xcodeproj -scheme Memozia -configuration Debug -destination 'platform=macOS' test -only-testing:MemoziaUITests
```

不要手改生成的 `.xcodeproj`。簽名團隊不可用時按本機環境配置後重生成工程。
測試 target 的 `TEST_HOST` 在 `project.yml` 中顯式指向 app 內部可執行檔案（`Contents/MacOS`），勿改回缺少該路徑的舊值。
改了 `Scripts/` 下的構建指令碼後必須重新執行 `xcodegen generate`：指令碼內容在生成階段寫進工程，否則構建仍跑舊副本。

## 3. 模型與首次執行

- 首啟同意隱私政策後直接進入主視窗。「幫助 → 首次使用指引」提供當前模式的完整教程。需要本機模型時再詢問下載，麥克風、系統錄音、語音識別、螢幕錄製、輔助功能和提醒事項在使用相應功能時請求。
- 系統語音識別透過 `SystemTranscription` / `SystemTranscriptionService` 在 macOS 26+ 使用 SpeechAnalyzer；語言資產由系統按需管理，不依賴 Whisper 模型目錄。`STTMode.defaultMode` 與體驗模式解析器按系統能力決定預設引擎，舊系統保留 WhisperKit 路徑。
- 本地 Whisper 透過設定選擇模型資料夾，預設目錄由 `WhisperModelFolder.defaultPath` 提供；模型與 tokenizer 檔案須完整，載入邏輯會解析子目錄。
- 設定頁「下載模型」可按檔位下載（`WhisperModelOption.catalog`），源可選 HuggingFace 官方或 HF-Mirror 映象（預設映象，見 `WhisperModelSource`）；下載走 `WhisperKit.download` 並顯式傳 endpoint，完成後從 `<模型文件夹>/models/<repo>/<档位>` 重新命名到 `<模型文件夹>/<档位>`，隨即載入該模型。下載任務經全域性處理佇列（`TaskCenter.whisperDownloadJob`），是**唯一支援真正暫停 / 續傳**的任務：取消（含暫停觸發的取消）保留已落盤分片與 `.cache` 後設資料，繼續時重新排程該步即從斷點續傳。
- 當前工程排除 `Resources/Models/**`，不要假設 App 內建 tiny/base/small/medium；模型只能由使用者手動放置或經上述下載獲得。
- 說話人分離模型由設定頁下載，或指定包含 segmentation.onnx / embedding.onnx 的目錄。下載與 Whisper 統一為「取消保留、重下續傳」：`SpeakerDiarizationService.downloadFile` 用 URLSession 流式寫臨時檔案，取消時把 `resumeData` 落盤為 `.resume`，重下時以 `downloadTask(withResumeData:)` 從斷點繼續。
- LLM 設定使用 OpenAI 相容服務；請求端沿用 URL 校驗，迴環 HTTP 豁免與任意區域網 HTTP 是不同情況。

## 4. 指令碼與資源

| 指令碼 | 用途 |
|---|---|
| [fix_onnxruntime_framework.sh](../../../Scripts/fix_onnxruntime_framework.sh) | scheme build pre-action 和 target preBuild 準備 ONNX Runtime 佈局並安裝 Sherpa no-TTS 構建 |
| [verify_embedded_frameworks.sh](../../../Scripts/verify_embedded_frameworks.sh) | postBuild 校驗 App 與 Xcode Run/Test 副本的 Sherpa 版本和動態庫引用，再重籤並校驗簽名 |
| [bump_build_number.sh](../../../Scripts/bump_build_number.sh) | 釋出前手動分配構建號，不在構建階段執行 |
| [bump_version.sh](../../../Scripts/bump_version.sh) | 釋出時手動 `patch` / `minor` / `major` 更新營銷版本，之後重生成工程 |

**ONNX Runtime 產物修復與校驗**（啟動崩潰防線）：

- 上游 ONNX Runtime framework 包含需規範化的實體目錄，Sherpa 動態庫也需改用應用包中 ONNX Runtime framework 的路徑，兩處調整分別保證簽名與啟動載入。
- [install_sherpa_no_tts.sh](../../../Scripts/install_sherpa_no_tts.sh) 使用同版本官方 no-TTS macOS 構建的 C API 動態庫，移除上游 SwiftPM 二進位制靜態編入的 eSpeak NG。首次準備時下載約 17 MB 歸檔並核對鎖定的 SHA-256，隨後從本次 SwiftPM 快取複用。離線構建可將已下載的歸檔路徑設為 `MEMOZIA_SHERPA_NO_TTS_ARCHIVE`。
- `Versions/Current` 為實體目錄還會在 Xcode 生成構建計劃時觸發 `Couldn't resolve framework symlink`，早於 target preBuild。`Memozia` scheme 的 build pre-action 因此先執行同一冪等修復指令碼；保留 target 階段兜底，檔案操作失敗立即報錯。命令列也應使用 `-scheme Memozia`。
- 修復指令碼只定位**本次構建**的產物：`BUILD_DIR` / `BUILD_ROOT` 都是 `…/DerivedData/<工程>/Build/Products`（不含配置目錄），`SourcePackages/artifacts` 位於其上級目錄（`../../`）；另支援釋出指令碼顯式傳入的 `MEMOZIA_PACKAGE_CACHE_PATH`、`OBJROOT` 與倉庫內 `.packages`（自定義 packageCachePath）。它不再遍歷其他工程的 DerivedData；`install_name_tool` 修復失敗會直接讓構建失敗。
- SwiftPM 會同時生成 `$(CONFIGURATION_BUILD_DIR)` 副本與 App 嵌入副本。Xcode Run/Test 會透過 `DYLD_LIBRARY_PATH` 優先載入前者；`install_name_tool` 又會使上游簽名失效，因此 postBuild 需用與 App 一致的身份重籤構建目錄副本。校驗指令碼同時檢查兩處的引用與簽名，防止「構建成功、除錯或測試啟動即被 AMFI 終止」。
- `Memozia` target 明確關閉 `ENABLE_USER_SCRIPT_SANDBOXING`：上述指令碼必須修改 SwiftPM 動態 hash 路徑下的二進位制產物，並讓 `codesign` 遞迴讀取 framework 及其擴充套件屬性，無法用固定的 Run Script Input/Output 列表完整宣告。該設定隻影響構建指令碼的執行沙箱，不會關閉 App Hardened Runtime 或最終程式碼簽名。

`Scripts/add_*l10n*.py` 屬一次性本地化維護工具，不是正常構建必需步驟。
`Scripts/fill_empty_l10n.py` 用於補齊 `Localizable.xcstrings` 的空條目：靜態解析各 `add_*l10n*.py` 的 `add(源文, [20 语言])` 取值（**不執行**它們，部分指令碼無 `__main__` 守衛、匯入即寫檔案），只寫當前缺少譯文的鍵與缺失的 zh-Hans 源文條目，已有譯文一律不覆蓋；寫入前校驗佔位符種類/數量與源文一致，並列出仍未覆蓋的鍵。
使用者文案位於 `Localizable.xcstrings`；語言列表由 `knownRegions` 和實際資源決定。修改佔位符需核對各語言型別。
圖示尺寸生成前核查當前源圖路徑及 Assets 引用，不依賴舊文件中的 `icon.png` 假設。
應用圖示使用 `Memozia/Resources/AppIcon.icon` 的原生 Icon Composer 資源。主介面空狀態和設定頁透過 `NSApplication.shared.applicationIconImage` 複用系統渲染後的應用圖示，包含統一的圓角、折角和陰影。排查圖示時同時檢查 Icon Composer 渲染和實際應用的系統圖示，不能只檢查 PNG 或 `.icns`。資源更新需同步 `AppIcon.icon/Assets/Artwork.png`，並由 Xcode 生成舊系統回退圖示。參見 [Apple 文件](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)。

## 5. 測試覆蓋與驗證邊界

- [MemoziaTests.swift](../../../MemoziaTests/MemoziaTests.swift)：時長、狀態/配置、匯入與影片命名、關鍵幀指紋與事件/名額純函式、匯出文件等。
- [KeyframeExtractorTests.swift](../../../MemoziaTests/KeyframeExtractorTests.swift)：代表幀跨時間窗判重與名額回填、`LLMService.visualChunks` 分段送幀（與上一行的分工：本檔案只測這兩個不變式）。
- [StabilityRegressionTests.swift](../../../MemoziaTests/StabilityRegressionTests.swift)：看門狗、可取消門閘、流式合批、超時預算、磁碟節拍、臨時目錄唯一性、失敗報告、詞典掃描等。
- [WhisperModelDownloadTests.swift](../../../MemoziaTests/WhisperModelDownloadTests.swift)：模型檔位名（glob 唯一性/精確倉庫目錄名）、下載源端點與預設值、`HF_ENDPOINT` 寫入、三件套就緒判定與檔位隔離（均為純邏輯，不聯網）。
- [LLMTitleGenerationTests.swift](../../../MemoziaTests/LLMTitleGenerationTests.swift)：本地標題的能力協商、流式/完整 JSON 相容、思考隔離、斷流、超時與取消；預設僅離線測試。真實本地服務驗證需設定 `TEST_RUNNER_MEMOZIA_VERIFY_LOCAL_TITLE=1`、`TEST_RUNNER_MEMOZIA_LOCAL_TITLE_URL`（本地 Base URL）和 `TEST_RUNNER_MEMOZIA_LOCAL_TITLE_MODEL`（模型 ID），並用 `-only-testing:MemoziaTests/LLMTitleGenerationTests` 執行；僅傳送合成文字。
- 不在文件維護測試數量或“永久透過”結論；以當前原始碼及實際執行結果為準。
- `ProcessingReliabilityTests` 覆蓋跨條目待辦、映象落盤、圖片替換、錄音寫佇列與任務引用釋放。單獨執行此套件並設定 `TEST_RUNNER_MEMOZIA_VERIFY_RECOVERY=1` 可以實際消費臨時目錄內的後臺佇列；加密用例使用 `TEST_RUNNER_MEMOZIA_EPHEMERAL_TEST_ENCRYPTION=1`。同時啟用兩項時，還驗證刪除錄音或快捷筆記與提醒事項匯出交錯時保留已提交的提醒，且不重建已刪除的資料夾；提醒事項使用替身服務。
- `python3 Scripts/runtime_verify/benchmark_long_transcript.py <Memozia 可执行文件>` 在臨時持久庫中做首次與重複對賬，逐次核對 3,000 個片段的歸屬。主執行緒最長延遲預設須低於 50 毫秒，可透過 `Memozia_MAINBLOCK_THRESHOLD_MS` 調整。此基準已納入 `run_all.sh`。
- `RecordingMergeTests` 用真實音訊檢查拼接順序、不同取樣率、轉寫偏移、待辦與映象保留、目錄原子交換/回滾及失敗不刪原件。測試可設定 `TEST_RUNNER_MEMOZIA_EPHEMERAL_TEST_ENCRYPTION=1` 使用程序內隨機測試金鑰（僅 Debug 測試宿主生效，不訪問使用者 Keychain）；密文測試產物只適用於該程序。完整合並/刪除/磁碟對賬用例另需 `TEST_RUNNER_MEMOZIA_VERIFY_RECORDING_MERGE=1`，必須以 `-only-testing:MemoziaTests/RecordingMergeTests` 單獨執行，避免非同步儲存根覆蓋影響其他 suite。
- 型別檢查不覆蓋連結、簽名和執行時；音訊裝置、許可權、Keychain、視窗、恢復及 worker 需按 [迴歸場景](../../TECH_DEBT.md) 選擇實測。

`ArchitectureBoundaryTests` 驗證模型端點授權、舊佇列相容、憑據讀失敗及 OCR 請求與流式還原。`BackgroundTaskQueueTests` 包含主佇列缺失後從備份入隊和認領的場景。

`ArchitectureStorageTests` 執行真實臨時檔案與記憶體索引，驗證臨時瀏覽、分片和後設資料防寫、卷離線及月份目錄不可讀時保留後臺任務。它會覆蓋程序級儲存根，需單獨執行，使用程序內測試金鑰。

```sh
TEST_RUNNER_MEMOZIA_VERIFY_ARCHITECTURE=1 TEST_RUNNER_MEMOZIA_EPHEMERAL_TEST_ENCRYPTION=1 DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Memozia.xcodeproj -scheme Memozia -configuration Debug -destination 'platform=macOS' test -only-testing:MemoziaTests/ArchitectureStorageTests
```

## 6. SDK 相容經驗

- AudioConverter 在 macOS 26+ 使用 provider/receiver 非同步路徑，保留舊系統 Reader/Writer 實現。
- SystemAudioCaptureService 的新實時寫入路徑使用 SampleBufferReceiver；MicCaptureService 的 macOS 27+ 路徑使用只讀 tap。
- 新 API 透過 availability 分支接入，不能為消除棄用警告提高應用最低部署版本。
- `deploymentTarget` 是當前工程使用的鍵；舊錯誤鍵 `deploymentTargets` 曾導致最低系統版本未正確生成。

## 7. 除錯與常見問題

| 場景 | 入口 |
|---|---|
| 分離閾值校準 | 應用可執行檔案 `--calibrate-diarization <音频> [阈值或 centroid/refine 模式] [模型目录]`；引數以 DiarizationCalibrator 為準 |
| worker 除錯 | 應用可執行檔案 `--background-worker` 會真實消費持久佇列，僅對隔離測試資料使用；協議見架構 §3 |
| 提醒事項 URL | `reminders_url_diagnostic` 偏好控制 RemindersURLDiagnostic；診斷檔案不作為常駐上下文 |
| 長錄音儲存失敗 | 檢查控制代碼數、磁碟和 PersistenceReporting 日誌；啟動 fd 限制提升見 ProcessLimits |
| 系統音訊無聲 | 檢查系統錄音許可權、聲音輸出裝置和首包 host time |
| 熱鍵/語言不生效 | 檢查使用者熱鍵配置、系統衝突；語言設定寫 AppleLanguages 後重啟 |
| TCC 除錯 | 僅明確的開發排障使用 DEBUG 清理路徑，不在釋出版自動重置授權 |

獨立更新源、公鑰和簽名更新包的流程見 [GitHub 釋出](../../GITHUB_RELEASE.md)；Developer ID、公證及有效聯絡渠道的驗收見 [釋出檢查](../../RELEASE_CHECKLIST.md)。

釋出前應重對映原始碼與 DerivedData 路徑，並在簽名前剝離除錯資訊。構建後檢查主程式、輔助程序及巢狀框架，確認安裝包不包含本機使用者目錄、憑據和使用者資料。構建日誌、原始測試報告、截圖與錄屏需單獨審查。分發方式和更新源驗收見 [GitHub 釋出](../../GITHUB_RELEASE.md)。

釋出、許可證與開源準備統一見 [釋出檢查](../../RELEASE_CHECKLIST.md)。

## 8. GitHub 安全檢查

當前 [CI 工作流](../../../.github/workflows/ci.yml) 會在介面測試後嘗試上傳 `UI-*.xcresult`。報告可能包含截圖、桌面錄屏、輔助功能介面文字及本機路徑。推送前應核對執行環境與報告內容，避免真實使用者資料進入自動上傳。需要限制外發時，可保留測試執行，將原始日誌和報告留在執行機，僅公開步驟結果。

[安全掃描工作流](../../../.github/workflows/codeql.yml) 在預設分支推送、PR、每週定時及手動觸發時執行：CodeQL 分析 Python 與 GitHub Actions；Swift/Objective-C 原始碼由 mobsfscan 進行安全模式檢查，結果以 SARIF 釋出到倉庫的 **Security and quality → Code scanning**。mobsfscan 是固定提交的 LGPL-3.0 開源 CI 工具，其依賴由上游鎖檔案安裝，不隨應用分發，不增加安裝包體積；規則檢查不能等同於編譯跟蹤或完整資料流分析。解析不完整的檔案會在執行摘要、註解和 SARIF 中標明覆蓋缺口；執行錯誤會讓任務失敗。

GitHub 當前[不支援 macOS 27 / Xcode 27 的 CodeQL 構建跟蹤](https://github.blog/changelog/2026-10-19-codeql-changes-for-macos-27-xcode-27-and-swift-6-4/)，因此沒有為掃描降低應用所需的 SDK，也不將 Swift 規則檢查標作 CodeQL 分析。應用的構建與 `Verify Embedded Frameworks` 繼續由 CI 和釋出流程執行。

[Swift 規則配置](../../../.github/mobsf.yml) 排除與 macOS 開源桌面專案無關的移動端鍵盤、越獄及反逆向控制。憑據、隨機數與傳輸安全規則保留；單條誤報須結合原始碼和系統 API 文件核對，並在 GitHub 告警中記錄理由。

Dependabot 漏洞告警讀取已提交的 `Package.resolved` 與工作流依賴。[Dependabot 配置](../../../.github/dependabot.yml) 每週為 GitHub Actions 依賴提出更新 PR；SPM 依賴繼續透過 `project.yml`、XcodeGen 和依賴鎖檔案的現有流程更新。自動檢查與告警不等於完成漏洞修復或人工安全審計。
