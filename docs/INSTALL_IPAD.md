# Native build and iPad installation

Current verified package: **0.3.1 (6)** from [run 46962166834](https://github.com/ralph-king/CantoLearning-public/actions/runs/46962166834), artifact **CantoLearning-unsigned**. All 123 tests passed. IPA SHA-256: **cbc18c7ee4a32bc62866ff6fef57e4e73c75c5313751545df7c15abf32ed0530**. Local package inspection passed; physical installation remains a separate check.

Use the manually dispatched Native iPad build and unsigned package workflow with approve_run enabled. It requires a public repository and uses the standard xcode-27 runner with Xcode 27.2. The app targets iPadOS 17 or newer.

The workflow runs portable/service, Swift core, simulator app and UI tests, then separately compiles the Release arm64 device app and packages it. Download the CantoLearning-unsigned artifact and native-build-evidence. Verify the IPA with tools/inspect-ipa.py and the SHA-256 from CI evidence. Artifacts expire after 14 days; retain local copies.

The IPA is unsigned. Use SideStore's current official setup/signing instructions: https://docs.sidestore.io/docs/installation/install.html . Transfer the IPA through Apple Devices file sharing or another private transfer. Keep com.ralph.cantolearning and the same signing account when updating; do not uninstall if retaining app data. No Apple credentials or pairing files belong in GitHub.

For 0.3.1, open Settings → Cantonese voice and diagnostics. Refresh the list, select an available Cantonese voice and verify the selection after reopening. Test sentence playback, Pause/Resume/Replay, 0.5–1.5× speed and cached playback offline. If a voice plays in iPad Settings but is absent in the app, share the diagnostic report. Simulator success does not prove physical speech quality or installation.
