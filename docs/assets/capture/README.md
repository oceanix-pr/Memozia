# Refreshing homepage screenshots

The eleven READMEs describe the current macOS app. Ten use their corresponding interface language: English, Simplified Chinese, Japanese, Korean, Spanish, French, Russian, Arabic, Thai and Vietnamese. The Malay page uses English screenshots and states that Malay is a page translation, not an available app interface.

`fixtures.json` supplies fictional product-team meetings, work-role speaker labels, transcripts, summaries and tasks. Audio fixtures are silent and playable. Keep examples focused on routine product work and write in a neutral, considerate tone. These assets demonstrate the interface, not recognition accuracy or processing speed.

Speaker assignments are explicit in each fixture. Keep role names and task ownership consistent when revising the demonstration content.

`HomepageCaptureUITests.swift` is an opt-in capture utility kept outside the test target. It uses the app's existing isolated interface-test entry point: a temporary home, temporary entry folders, an in-memory database and a process-only encryption key. It does not access personal recordings or Keychain, run inference, download models, start a recording, or export tasks to Reminders. The UI test launches and terminates the app, so close your normal Memozia session first.

From the repository root, temporarily add the capture utility and generate the project:

```sh
cp docs/assets/capture/HomepageCaptureUITests.swift MemoziaUITests/
xcodegen generate
```

Run the capture in an unlocked macOS desktop session with UI automation enabled. Fixture JSON is passed through the environment because the test runner may not be allowed to read the repository's Documents folder:

```sh
python3 - <<'PY'
import os
import subprocess
from pathlib import Path

env = os.environ.copy()
env['DEVELOPER_DIR'] = '/Applications/Xcode.app/Contents/Developer'
env['TEST_RUNNER_MEMOZIA_CAPTURE_FIXTURES_JSON'] = Path('docs/assets/capture/fixtures.json').read_text()
subprocess.run([
    'xcodebuild', '-project', 'Memozia.xcodeproj', '-scheme', 'Memozia',
    '-configuration', 'Debug', '-destination', 'platform=macOS', 'test',
    '-only-testing:MemoziaUITests/HomepageCaptureUITests',
    '-resultBundlePath', '/tmp/memozia-homepage.xcresult',
], env=env, check=True)
PY
```

Use a fresh result-bundle path for each run. Remove the temporary test file and regenerate the project after capture, including after a failed run:

```sh
rm MemoziaUITests/HomepageCaptureUITests.swift
xcodegen generate
```

Export the result bundle's attachments:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun xcresulttool export attachments \
  --path /tmp/memozia-homepage.xcresult \
  --output-path /tmp/memozia-homepage-attachments
```

The export manifest maps `homepage_<language>_<screen>` attachment names to their PNG files. Copy only those named attachments to `docs/assets/screenshots/<language>/`, using `01-workspace.png`, `02-transcript.png`, `03-summary.png` and `04-action-items.png`. Do not publish the result bundle, diagnostic hierarchies or full desktop recordings; they are not homepage assets.

Inspect every window for the correct locale, populated content, clipping, stray tooltips and selection state. Check Arabic right-to-left layout separately. Read the fixture text in every language for neutral wording and consistency between speakers, summaries and task ownership. Keep the screenshots unmodified.

The GIF/MP4 is a 24-second silent slideshow of the four English screenshots, six seconds per screen. Use the current `icon.png` for `../logo.png` and refresh the sharing card with the code-rendered layout:

```sh
swift -module-cache-path /tmp/memozia-media-swift-cache docs/assets/capture/render-social.swift "$PWD"
python3 docs/assets/capture/render-tour.py
```

Before committing, check all eleven README language links and media paths, and retain any unrelated staged or unstaged work.
