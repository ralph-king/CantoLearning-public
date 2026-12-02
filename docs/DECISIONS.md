# Architecture decisions

The native app uses SwiftUI, a versioned local-first domain model, injectable services and AVFoundation. Swift core tests run separately from simulator UI tests and the arm64 device build. Keep bundle identity stable for sideloaded updates.

Selections retain occurrence-aware tokens and Unicode-safe optional grapheme offsets. Display punctuation does not mutate canonical lesson readings. Mandarin equivalents are contextual; Hokkien includes explicit dialect/orthography/provenance and draft status.

Audio uses validated Hong Kong Cantonese system voices and persistent WAVs keyed by normalized text, exact voice ID and synthesis version. Playback speed is excluded from the key. Explicit voice choices never silently fall back; previously saved files remain playable if a system voice disappears. Diagnostics describe actual OS-exposed voices, not assumed installation state. Personal voices and Mandarin audio are excluded.

Lesson generation is optional and requires a separately authorized private authenticated backend with server-held provider credentials, idempotency, bounded requests and spending reservations. No master keys belong in the app or repository. Creating from a selection prefills the existing form without starting generation.

Version 0.4.0 unifies selection: whole-word taps, precise grapheme handle ranges, and canonical authored spans when a whole token/phrase is selected. Exposure details use linked occurrence IDs; grammar patterns label their linked example. Speaker A/B map by first appearance; selected voice IDs persist separately and whole dialogue playback sequences exact per-turn cached files.

Speaking practice records locally for at most 60 seconds, stops on background/interruption and discards temporary audio on close. Explicit Keep retains one protected attempt per exact target, excluded from iCloud and lesson backups. No recording upload exists. Optional Speech-framework text comparison requires authorization, availability and supportsOnDeviceRecognition before setting requiresOnDeviceRecognition=true. No cloud fallback, expected-answer priming, paid request, or fabricated score. Comparison ignores punctuation/whitespace and never equates a text match with correct Cantonese tones. Validated cloud pronunciation assessment remains deferred; microphone/recognition behavior needs physical testing.

This public repository starts from a clean source snapshot. Its history does not include personal development handoffs or private deployment metadata. CI is manual and public-only on GitHub's standard xcode-27 runner, which is free for public repositories. Do not enable paid runners or billing.

Run 46962166834 verified all 123 tests and the unsigned 0.3.1 device package. Sinji's observed yue-HK locale establishes a real compatibility issue with the prior exact zh-HK filter. Actual local rendering passed, while physical Enhanced voice quality still requires review. Keep the precise Hong Kong Cantonese allowlist; never infer Cantonese from a requested locale if the resolver actually returns another language.
