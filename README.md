# CantoLearning

Version 0.4.0 (7) adds separate dialogue voice choices, one word/character highlighter with selection audio and lesson creation, expanded exposure details, and local recording with optional on-device transcript comparison. Transcript comparison is experimental and does not grade pronunciation or tones. See docs/STATUS.md for actual build and device verification.

Native SwiftUI iPad app for colloquial Hong Kong Cantonese. This public source snapshot contains the app, sample teaching content, tests and an unsigned IPA build pipeline. Personal operational notes, account details, credentials and private development history are excluded.

## Current implementation

- Paragraph Builder ends in one paragraph; Dialogue Builder retains exactly 20 alternating turns.
- Native word/phrase highlighting and optional occurrence-aware character selection.
- Cantonese/Jyutping/English, Mandarin/Pinyin references, and explicitly labeled draft Hokkien references.
- Local lessons, progress, preferences, backups and restore.
- Cached on-device Hong Kong Cantonese speech, playback speed and a saved voice picker with diagnostics.
- Optional authenticated lesson/character generation through a separately configured private service. Ordinary fixture use and audio require no provider key or paid API calls.

Version 0.4.0 (7) passed [native CI](https://github.com/ralph-king/CantoLearning-public/actions/runs/46992053505): 135 tests, zero failures/skips, including real Sinji speech rendering, plus the Release arm64 build. The unsigned IPA passed local integrity, identity and resource checks. Source bundle ID remains `com.ralph.cantolearning`. Physical recording/recognition and voice quality require device testing; validated pronunciation assessment remains deferred. Linguistic accuracy is not certified by automated tests.

## Build and test

Windows with Node 24: `node tools/validate-fixtures.mjs`, then `node --test tests/*.test.mjs service/tests/*.test.mjs`.

Mac with Xcode 27.2: `bash scripts/build-macos.sh`. The script tests core/app/UI behavior, builds an arm64 device app and packages an unsigned IPA. See `docs/INSTALL_IPAD.md`.

The GitHub workflows run only on manual dispatch with `approve_run=true`, only in a public repository, using the free standard `xcode-27` runner. They use no provider or Apple credentials and make no paid API calls. If the repository becomes private, these workflows skip rather than consume private build allowance.

Read `docs/STATUS.md` for actual verification. `PROJECT_SPEC.md` and `START_HERE.md` preserve the original product brief, not current deployment status. Source publication does not grant access to anyone's private lesson service or data.
