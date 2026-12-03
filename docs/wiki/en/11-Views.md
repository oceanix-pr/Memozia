# 11 · Views

[← Home](Home.md) · Source: [Memozia/Views](../../../Memozia/Views)

The SwiftUI interface uses a two-column `NavigationSplitView`, observable ViewModels, and SwiftData `@Query`.

## 1. View inventory

| View | Responsibility |
|---|---|
| [RootView](../../../Memozia/Views/RootView.swift) | Layout, notifications, import, dialogs, lifecycle orchestration |
| [RecordingListView](../../../Memozia/Views/RecordingListView.swift) | Combined recording/note sidebar and media import; capture toolbar entry in Pro |
| [RecordingDetailView](../../../Memozia/Views/RecordingDetailView.swift) | Player, Transcript/Visual/Summary tabs, shared model selector |
| [TranscriptView](../../../Memozia/Views/TranscriptView.swift) | Transcript display, editing, search |
| [SummaryView](../../../Memozia/Views/SummaryView.swift) | Meeting/overview summaries, streaming, tasks |
| [VideoUnderstandingView](../../../Memozia/Views/VideoUnderstandingView.swift) | Video playback, visual analysis, keyframe timeline |
| [QuickNoteDetailView](../../../Memozia/Views/QuickNoteDetailView.swift) | Note detail |
| [SettingsView](../../../Memozia/Views/SettingsView.swift) | Settings, privacy policy, consent management |
| [MarkdownView](../../../Memozia/Views/MarkdownView.swift) | Block-level Markdown renderer |
| [TextFindReplace](../../../Memozia/Views/TextFindReplace.swift) | Find/replace component |
| [HelpView](../../../Memozia/Views/HelpView.swift) | Built-in documentation |
| [OnboardingView](../../../Memozia/Views/OnboardingView.swift) | Experience-specific feature introduction; models prepared at use time |
| [PrivacyConsentView](../../../Memozia/Views/PrivacyConsentView.swift) | Policy consent and separate voiceprint consent |
| [PrivacyPolicyDetailView](../../../Memozia/Views/Settings/PrivacyPolicyDetailView.swift) | Full policy, voiceprint consent, general consent withdrawal |
| [QueuePanelView](../../../Memozia/Views/QueuePanelView.swift) | `QueueToolbarButton` and running/queued/recently failed work |
| [OneClickPreviewView](../../../Memozia/Views/OneClickPreviewView.swift) | `OneClickPlan`, run/skip preview, retranscription choice, cloud data scope |
| [OverlayAnnotationView](../../../Memozia/Views/Screenshot/OverlayAnnotationView.swift) | Screenshot annotation canvas |
| [ScreenshotOverlayController](../../../Memozia/Views/Screenshot/ScreenshotOverlayController.swift) | Capture session controller; see [Screenshots](07-Screenshots-and-OCR.md) |

## 2. RootView

### 2.1 Structure

Layered computed properties keep type checking manageable:

```text
body = dialogLayers
  .overlay(progressOverlay)
  .contextMenu(forSelectionType: ListItem.self)
  .modifier(ExportModifiers)
  .modifier(LifecycleTasksModifier)
```

`observerLayers` owns the split view, notification listeners, and first appearance; `sheetAndAlertLayers` adds privacy/onboarding/settings/help and errors; the final dialog layer handles confirmation, export, and sharing. Progress overlays cover capture/import. `ExportModifiers` provides Markdown/PDF and recording sharing. Startup lifecycle work is serial.

### 2.2 Main mechanisms

- **Notifications:** Recording controls/shortcut, screenshot controls, saved images, permission/errors, settings, help, clipboard notes; see [Architecture](02-Architecture.md), §6.
- **First launch.** After privacy consent, users can record, import a file, create a note, or open the getting-started guide from the empty library. Standard users choose an online or in-person meeting when they first start recording.
- **Sidebar:** Import audio/video, create note, capture in Pro, delete, rename, reconcile disk, start/stop recording, and validate dropped files.
- **Detail routing:** Selected recording/note determines the detail view and its transcription/cancellation/model/reminder dependencies.
- **Queue:** The persistent upper-right toolbar entry changes icon for failures/activity and opens `QueuePanelView`. Root extensions construct Jobs/Steps for transcription, summaries, titles, visuals, tasks, and one-click work. Steps await existing ViewModel operations, update persistent `ProcessingStatus`, and report stable `TaskErrorCode` values.
- **One-click processing:** List context menu, right side of recording playback, and beside note task extraction all call `presentOneClickPreview(_:)`, then `enqueueOneClick(_:plan:)`. The order is transcription → visuals for video → summary → tasks. Already completed transcription is skipped unless explicitly reselected; manually edited text is backed up before replacement. Notes use summary → tasks. Recordings default to meeting summaries; notes use overview summaries. Tasks are saved locally and are not automatically sent to Reminders. A banner opens the queue through `openTaskQueuePanel`.
- **Selection:** `ListItem.recording(AudioRecording)` / `.quickNote(QuickNote)` supports Pro multi-selection for deletion/export.
- **Export:** Separate Markdown/PDF choices for transcripts and summaries, plus copying text and original audio export. `MarkdownPDFRenderer` lays out off the main thread before showing `fileExporter`, so errors appear before choosing a destination.

The empty library and an unselected detail show recording, import, and new-note actions. They wrap vertically in narrow windows. The toolbar keeps recording/capture above the sidebar, with import, new note, refresh, and processing queue in the main toolbar. The note editor uses ⌘Return to save and Escape to cancel. A failed save shows the cause in the editor and preserves the draft. Clipboard creation is available while the editor is empty. Shared metadata colors adapt to light/dark appearance and increased contrast. Reduced Motion disables added state, search-jump, and image-zoom animations.

## 3. RecordingListView

| Feature | Behavior |
|---|---|
| Layout | Native `.listStyle(.sidebar)` and multi-selection. The sidebar prefers 320 pt and can be resized between 240 and 400 pt. |
| Search | Filter the sidebar from a field at its top. ⌘F focuses it and Escape clears before releasing focus. Debounce typing by 300 ms and restore the list immediately on clear. Progress and read errors appear near the field. Use system glass on macOS 26 or later, with an opaque fallback on earlier systems and when Reduce Transparency or Increase Contrast is enabled. Shorten the placeholder when a full translation does not fit. |
| Window title | Memozia · 闻墨集 |
| Groups | Month sections with `expandedBinding` |
| Rows | Shared `LibraryEntryRow`, inline rename, and swipe delete. `EntryIcon` distinguishes four media sources. `LibraryRowStatus` prioritizes pending, running, and failed transcription before extracted-task counts or summary status. A count means all extracted tasks. |
| Full-text search | A per-sidebar `FullTextSearch.Index` reads recordings, notes, and tasks in background batches. Decrypted text remains in a 24 MiB memory cache. Results retain recording timestamps for seeking. Month-section identity includes ordered entry IDs, preserving selection and unaffected expansion states. |

## 4. RecordingDetailView

`EntryDetailTitle` displays and renames the title. The next row contains play/pause, elapsed time, a seek slider, total duration, and one-click processing. The action moves below the controls when space is limited. `AudioPlayerState` wraps AVPlayer. `WaveformStrip` uses local peaks from `WaveformAnalyzer` and supports click/drag seeking. Loading and read failures remain distinct. An absent source hides the waveform. Transcript and Summary use separate tabs, with Visual added for Pro video entries through `availableTabs(experience:hasVideoAttachment:)`. Pro Summary and Visual share `LLMModelSelectorBar`. Model changes persist the global active configuration. One-click processing opens a preview before enqueueing.

After saving capture, RootView shows a non-modal information/warning banner for eight seconds. View Details selects the entry and expands `captureReportSection`. The detail page reads `capture_report.json` to show track interruption ranges, recovery state, and mute evidence; read failure is visible rather than treated as a clean capture. Unresolved live issues retain a banner and device-check action. Actual save failures retain an error dialog and Finder action.

## 5. TranscriptView

| Feature | Behavior |
|---|---|
| Display/edit | Toggle Markdown and TextEditor; increment `transcriptVersion` after saving to rebuild cache |
| Rendering | Segment count, matching-text highlighting, MarkdownView |
| Actions | Search, transcription, copy, editing, and supported voiceprint registration. Return advances through matches and Escape clears the query. Search and action buttons move to separate rows in a narrow window. Edit mode offers find/replace, cancel, and save. |

## 6. SummaryView

The body combines streaming output, editing, tasks, and sheets. `StreamingMarkdownView` batches output at most every 200 ms and parses it in the background. Standard mode offers a single summary action. Pro exposes Meeting Summary and Overview Summary. Compact buttons keep distinct group/text symbols and tooltips. History, copying, editing, task extraction, and confirmed Reminders export remain available according to state.

## 7. VideoUnderstandingView

The Visual page embeds video playback, starts visual analysis manually, labels image-understanding versus local-OCR paths, and presents horizontally cached keyframes. Clicking a frame seeks precisely. Entering the tab pauses the top audio player to avoid simultaneous playback.

## 8. QuickNoteDetailView

Notes share `EntryDetailTitle` with recordings. Summary generation, task extraction, and one-click processing sit below the title. Only one-click processing uses the prominent style. It previews overview summary → tasks before enqueueing. Model selection and actions wrap when needed. `SettingsViewModel.setActiveLLMConfig` persists the shared active model. An empty task area uses one labeled Add Task action.

### 8.1 Text-to-speech

Text notes expose speech synthesis only when the explicit app language is Simplified/Traditional Chinese, or when following the system and its first preferred language is Chinese. Switching away closes the panel and cancels synthesis. `NoteSpeechAvailability` prioritizes explicit app selection; system-following reads global `AppleLanguages`, avoiding app override/cache effects and not enabling the feature merely because Chinese is a secondary preference. Opening is disabled while editing body/summary.

`NoteSpeechView`/`NoteSpeechViewModel` use an opening-time snapshot. Controls include voice language/region, gender only when actually supplied, speech rate, an initial preview, playback, and full export. Unknown gender displays the voice name only. Missing voices lead to system download instructions and refresh. Closing cancels work and removes temporary audio; it creates no recording and enters no background queue.

`SpeechTextPreparer` shares `TranscriptMarkdownBuilder`: retain text order, headings, link labels, lists, quotes, and tables; skip code/images; split long input preferentially at sentence endings. `NativeSpeechService` serially calls `AVSpeechSynthesizer.write`. A lock-protected `SpeechAudioSink` writes WAV without inheriting MainActor in callbacks. Cancellation seals output and resumes waiters; a 30-second no-callback watchdog handles hangs; chunk tokens reject late output. `SpeechAudioEncoder` streams M4A encoding on a separate actor. MP3 is offered only if the system supports it; no third-party encoder is bundled. AAC bitrate matches the voice sample rate through the system encoder.

Temporary audio lives in a user-private directory outside entry scans and recording recovery. Export stages beside the destination and atomically replaces it; cancellation/failure preserves existing files. UI strings cover all `knownRegions` in `Localizable.xcstrings`. See `NoteSpeechTests.swift` for regressions.

## 9. SettingsView

### 9.1 Layout and search

A searchable sidebar routes to grouped forms. Search covers settings and commands, with names and current shortcuts from `AppCommandCatalog`, shared with menus/help. Results with `settingsDestination` navigate there; commands without one, such as a new note, are informational.

`AppExperienceStore` selects information density. Standard mode offers transcription readiness, intelligent-service connection, meeting scenario, shortcuts, data status, and About. Pro exposes all engines, models, capture, tasks, dictionary, voiceprints, and storage controls. The experience switch lives in About; a now-hidden selected page resets to the first visible group.

### 9.2 Groups

| Group | Contents |
|---|---|
| stt | Engine, model download/folder selection, cloud API, language. Whisper downloads use `TaskCenter.whisperDownloadJob` and queue pause/resume |
| llm | CRUD for name/baseURL/model/apiKey/isLocal/supportsVision and connection tests |
| recording | Source, input device, start-muted preference, disk space, mute notices |
| screenshot | Screen permission, capture mode, recording preferences |
| hotkeys | Recording/screenshot/full-screen shortcut recording, failures, default-recording conflict fallback; Standard hides the full-screen row |
| todo | Default Reminders list and advance notification |
| dictionary | Create/edit/delete, synchronize from voiceprints, update de-identification |
| voiceprints | Inspect/delete voiceprints |
| data | Storage location and disk reconciliation; iCloud is disabled with no sync-state entry |
| about | Version, privacy consent and licenses; update controls appear only after a feed is configured |

### 9.3 Progressive disclosure

Standard mode maps online/in-person meetings to capture sources and hides track/device/mute policies. Summaries have one automatic action; model/template choice, advanced editing, and task structure remain Pro features. Existing visual notes remain readable in Standard, while new analysis, reanalysis, and original-video cleanup are unavailable. Standard uses single selection and hides bulk/hide/title-refinement actions; Pro restores them.

Transcription language, Chinese script, and summary language are shared by Standard and Pro in **Settings → Speech-to-Text → Language Settings**. Detail pages and the one-click preview do not offer per-entry language controls. New jobs snapshot these global choices; queued jobs keep their saved choices. Archived `languages.json` files no longer override processing settings.

## 10. MarkdownView

UI and PDF share `TranscriptMarkdownBuilder.parseBlocks`/`TranscriptBlock`. Supported blocks include H1–H6 and Setext headings, soft/hard breaks, nested/task lists, backtick/tilde fences, nested quotes, rules, and pipe tables. A table requires a matching separator row; outer pipes are optional. Preserve empty cells, escaped pipes, and alignment; pad short rows and ignore cells beyond the header width.

Native Grid tables wrap long cells and scroll wide tables horizontally. Headings, paragraphs, lists, and cells share `AttributedString(markdown:options:.inlineOnlyPreservingWhitespace)`; code remains literal. Search highlighting also covers headings/code/cells. `TranscriptCache` supplies background-parsed transcript blocks; other static text uses a multi-document LRU cache bounded by count and bytes.

Streaming summaries batch parse off the main thread instead of reparsing all text per token. PDF draws cells/borders, repeats ordinary headers across pages, and continues oversized cells on later pages. A header requiring pagination is not repeated. CoreText handles PDF inline style; strikethrough removes markup only. Complete CommonMark/GFM, HTML, equations, and images are not promised. See `MarkdownPDFRendererTests.swift`.

## 11. Help, onboarding, and consent

- **HelpView.** Searches localized topics and shows instructions and keyboard shortcuts for the active mode. Troubleshooting includes the current meeting type and the active summary model.
- **OnboardingView.** Help → Getting Started opens a separate window with the guide for the current mode. Major and minor upgrades with release notes show a short summary once.
- **PrivacyConsentView:** First-launch consent covering collection, permissions, transmission, local storage, screen sharing, user rights, and third-party boundaries. `interactiveDismissDisabled` requires an explicit choice.

## 12. Removed iOS Share Extension

The old `MemoziaShareExtension/ShareExtensionView.swift` and iOS export `ShareSheet` were removed with iOS support. Do not add iOS view or extension branches.
