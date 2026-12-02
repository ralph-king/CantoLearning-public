# Public build status

## 0.4.0 (7) — verified unsigned package

[Run 46992053505](https://github.com/ralph-king/CantoLearning-public/actions/runs/46992053505) passed source **2d76dfba10b9c14e212d4ff62808fa6adc73da53**, completing **2026-12-02 23:35:25 UTC**. **135 tests passed, zero failures/skips:** 56 portable/service, 39 core, 31 app, 9 UI. Separate Release arm64 device build passed. Job duration: 25m14s. The three initial UI failures below are resolved; assertions remain intact, no retries.

Artifact **CantoLearning-unsigned**, version **0.4.0 (7)**, **838,351 bytes**, bundle **com.ralph.cantolearning**, minimum iPadOS 17.0, SDK 27.2. SHA-256: **cff57bdcbf3c483cff1718da2ea02c1a2d6d491c30e7daafb168cf3206753c01**. Local checksum/CRC/archive paths, arm64/device identity, exact fixture/supplement bytes, permission descriptions and sensitive-content checks passed. This is unsigned; physical installation remains unverified.

Actual toolchain: macOS 27.0.1 (26A434), image macos27/20261123.0387.2, Xcode 27.2 (27B52), Swift 6.4.2, Node 24.22.3, iPad A16 simulator SDK 27.2. Real Sinji Default/yue-HK rendering passed with a 2.687-second playable WAV (52.895-second test), without a pronunciation-quality claim. Exposure and practice screenshots were visually inspected. Native tests include saved speaker routing/sequential cached playback, selection adjustment, seeded creation, expanded history, and denied/unavailable/cancelled local Speech checks. No actual microphone capture or Speech authorization in CI.

Remaining diagnostics: nested-capture ownership warnings in PracticeView.swift:43/55, audio-session main-thread activation advisories and expected AppIntents metadata extraction skip. No failing tests or observed hangs; review capture declarations and asynchronous session activation in a future small change with regression coverage.

Implemented: A/B Cantonese voice choices and sequential per-turn cached playback, selected-range audio, unified word/character highlighter, expandable exposure rows with contextual references/English/Jyutping, and a prefilled lesson form from selection. Generation remains explicit. Local microphone capture is limited to 60 seconds; replay/retry/Keep/delete are available. Temporary recordings are discarded on close unless explicitly kept, retained attempts are excluded from iCloud and lesson backups. Optional on-device Cantonese transcript comparison refuses cloud fallback and does not assess pronunciation or tones.

Local contract/service tests: 56 passed; fixture and build configuration audits passed. Added core/app/UI tests passed native CI; the new package is verified above. Stable bundle ID com.ralph.cantolearning; no live provider calls or recording uploads in automated tests. Physical recording permissions, route interruptions, recognition availability/quality and separate voice playback require device acceptance. Siri voices remain unavailable when not exposed by Apple's public speech API.

Initial native run [46984741614](https://github.com/ralph-king/CantoLearning-public/actions/runs/46984741614) compiled source 7741106 and passed all 39 core / 29 app tests, including sequential local playback and real Cantonese rendering, plus 56 portable/service tests. Six UI tests passed; three failed. Two automated taps targeted offscreen/footer-covered controls despite XCTest reporting hittability; exposure details were displayed but inherited the row container identifier. Corrected scrolling and identifier scope without removing assertions. Added local speech denial/unavailability/cancel tests. The successful full rerun above produced the verified package; the initial failed test gate produced no arm64 package or IPA.

## 0.3.1 (6)

Implemented: Cantonese voice picker, saved device-local choice, explicit compatible locale recognition, direct-language lookup fallback, separate voice caches and shareable voice diagnostics. No Mandarin or personal-voice fallback. Existing lessons, identifiers and audio cache format remain unchanged.

Verified [run 46962166834](https://github.com/ralph-king/CantoLearning-public/actions/runs/46962166834), source **62423737c0991834522e0801b105f68ddf410619**, completed **2026-12-02 20:57:04 UTC**. **123 tests passed, zero failures/skips:** 56 portable/service, 35 Swift core, 25 app and 7 UI. Separate Release arm64 build passed. Local workflow audit, IPA checksum/CRC/device identity, fixture/supplement integrity and sensitive-content scan passed.

Unsigned IPA artifact: **CantoLearning-unsigned**, **736,575 bytes**, **0.3.1 (6)**, `com.ralph.cantolearning`, minimum iPadOS 17.0. SHA-256: **cbc18c7ee4a32bc62866ff6fef57e4e73c75c5313751545df7c15abf32ed0530**. Actual runner: macOS 27.0.1 (26A434), image macos27/20261123.0387.2, Xcode 27.2 (27B52), Swift 6.4.2, Node 24.22.3, iPad A16 simulator SDK 27.2. Native job duration: 31m36s after queueing.

The simulator exposed 68 voices including **Sinji / Default / yue-HK** (`com.apple.voice.super-compact.zh-HK.Sinji`). The old exact zh-HK filter would reject this real locale. Native rendering produced a playable 2.687-second WAV, attached to the test evidence. Cold voice discovery/render took 251.531 seconds. The voice-settings UI test passed and its screenshot was visually inspected. Mock tests verify persisted selection, independent caches and unavailable-voice errors without silently switching. Physical Enhanced voice playback/quality and iPad update retention remain unverified.

Next: install with SideStore, then test Settings → Cantonese voice and diagnostics, saved choice, playback/replay/speed/offline use. If a downloaded Cantonese voice is missing, share the local report rather than assume it is uninstalled. Artifacts expire after 14 days; preserve downloaded evidence locally.

Future contributions must exclude credentials, private connection files, account/billing records, recordings and private lessons. The sample breakfast lesson is a synthetic test fixture. No live generation or service deployment occurs in CI.
