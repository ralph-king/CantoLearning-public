# CantoLearning

Native SwiftUI iPad app for colloquial Hong Kong Cantonese. This public source snapshot contains the app, sample teaching content, tests and an unsigned IPA build pipeline. Personal operational notes, account details, credentials and private development history are excluded.

## Current implementation

- Paragraph Builder ends in one paragraph; Dialogue Builder retains exactly 20 alternating turns.
- Native word/phrase highlighting and optional occurrence-aware character selection.
- Cantonese/Jyutping/English, Mandarin/Pinyin references, and explicitly labeled draft Hokkien references.
- Local lessons, progress, preferences, backups and restore.
- Cached on-device Hong Kong Cantonese speech, playback speed and a saved voice picker with diagnostics.
- Optional authenticated lesson/character generation through a separately configured private service. Ordinary fixture use and audio require no provider key or paid API calls.

Version 0.3.1 (6) includes voice selection/detection changes awaiting native CI and physical playback verification. Source bundle ID remains `com.ralph.cantolearning`. Recording/assessment is deferred. Linguistic accuracy and physical speech quality are not certified by automated tests.

## Build and test

Windows with Node 24: `node tools/validate-fixtures.mjs`, then `node --test tests/*.test.mjs service/tests/*.test.mjs`.

Mac with Xcode 27.2: `bash scripts/build-macos.sh`. The script tests core/app/UI behavior, builds an arm64 device app and packages an unsigned IPA. See `docs/INSTALL_IPAD.md`.

The GitHub workflows run only on manual dispatch with `approve_run=true`, only in a public repository, using the free standard `xcode-27` runner. They use no provider or Apple credentials and make no paid API calls. If the repository becomes private, these workflows skip rather than consume private build allowance.

Read `docs/STATUS.md` for actual verification. `PROJECT_SPEC.md` and `START_HERE.md` preserve the original product brief, not current deployment status. Source publication does not grant access to anyone's private lesson service or data.
