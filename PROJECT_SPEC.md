# CantoLearning — product and engineering specification

**Version:** 0.1 · December 1, 2026  
**Owner:** Personal-use language-learning project  
**Local workspace:** `CantoLearning/`  
**Target:** Native iPadOS app, developed on Windows using Codex, built on macOS CI, sideloaded for private use.  
**Status:** Requirements handoff; no application has been built, deployed, or API-tested yet.

This document is the product source of truth. `AGENTS.md` describes how coding agents should work, and `START_HERE.md` defines the initial implementation task. Owner decisions override proposed defaults. Record consequential changes in a decision log; do not silently substitute requirements.

## 1. Product vision

CantoLearning is a Cantonese-first, AI-assisted learning app built around **progressive exposure AND progressive mastery**. Start each lesson with one vocabulary item, expand it into meaningful phrases and sentences, then finish with either a single connected paragraph or a two-person dialogue. Repetition and new exposure are equally important: retain previous material while gradually introducing vocabulary, grammar, sentence-ending particles, idioms, slang, and natural Hong Kong conversational expressions. Learners should not be blocked from progressing until they attain a perfect score.

The learning loop is listen → understand → repeat/record → receive feedback → optionally retry → expand → revisit earlier content in context. The learner controls the pace and may revisit or skip stages. This is not merely a translation app, a flashcard app, or an unrestricted AI chatbot. Its distinguishing feature is coherent, cumulative lesson generation with contextual multilingual comparison and speaking practice.

### Scope decisions (owner-confirmed)

- Primary learning language: natural spoken Hong Kong Cantonese, written in traditional characters, with tone-numbered Jyutping and English meanings.
- Mandarin reference: natural Mandarin in simplified characters plus tone-marked Hanyu Pinyin. No Mandarin audio or speaking assessment in this version.
- Hokkien reference: prefer authentic Philippine Hokkien (traditional characters where appropriate plus Lannang Orthography); use POJ when reliable Philippine Hokkien/Lannang output is not feasible. No Hokkien audio or speaking assessment in this version. Distinguish orthography from dialect and clearly label a non-Philippine fallback.
- Cantonese listening, repeat-after-me recording and pronunciation feedback at every stage.
- Generated Cantonese audio is stored locally and replayed without another generation call. Adjustable playback speed works with cached audio.
- Contextual text selection must work for multi-character words, phrases and larger meaningful spans, not just isolated characters. Provide a direct English translation of the selected span in context.
- Two modes only at launch: Paragraph Builder, ending at one paragraph; Dialogue Builder, ending at ten lines from each of two speakers (20 turns total).
- Native iPad app; Windows workstation, GitHub macOS CI and SideStore are the chosen development/deployment direction, subject to a working installation test.

### Proposed defaults (not hard owner requirements)

- iPadOS 17+ to use SwiftData, subject to the actual device OS and toolchain; prefer the oldest practical deployment target compatible with the selected stack.
- A local-first architecture and single-learner profile; no account system, ads, subscriptions, social functions or App Store release in the initial version.
- Default interface language English. Default playback speed 1.0x, selectable 0.5–1.5x with intermediate steps. Optional two distinguishable Cantonese voices for dialogue, subject to voice tests.
- Suggested stage counts below; length and complexity inside those limits can adapt. No hard pass/fail threshold for stage navigation.
- Initial implementation uses mock providers and bundled fixture content, with live cloud integration following verified native build and installation.

## 2. Lesson modes

### Mode 1 — Paragraph Builder

A lesson builds one coherent situation, narrative, or description from the seed item. Default stages:

| Stage | Content | Learning behavior |
|---|---|---|
| 1 | One meaningful vocabulary item | Listen, understand, repeat; item can contain multiple characters or form a lexical phrase |
| 2 | Short phrase incorporating the item | Add a small amount of new material |
| 3 | Complete natural sentence | Add a grammatical construction or contextual vocabulary |
| 4 | Two or three connected sentences | Retain/reuse the earlier content and add detail, connectors, particles or expressions |
| 5 | One coherent paragraph (suggested 5–8 sentences) | Integrate earlier material with new structures and vocabulary; practice individual sentences and the full paragraph |

The number of sentences is a proposed target, not a rigid quota. Do not produce multiple paragraphs. Preserve the narrative perspective and context throughout. Earlier material should be retained where natural; if rephrasing is pedagogically useful, retain the meaning and seed vocabulary and make the change clear. Avoid padding or mechanically concatenated sentences.

Example fixture progression (Cantonese; complete reference fields to be supplied and checked when implementing):

1. 食飯 — sik6 faan6 — eat a meal.
2. 一齊食飯 — jat1 cai4 sik6 faan6 — eat together.
3. 今晚我想同朋友一齊食飯。— Tonight, I want to have dinner with a friend.
4. 今晚我想同朋友一齊食飯。我哋好耐冇見喇，所以想傾吓偈。— Add that we haven't seen each other for a long time and want to catch up.
5. 今晚我想同朋友一齊食飯。我哋好耐冇見喇，所以想傾吓偈。佢六點先收工，我哋約咗七點見。間餐廳喺我屋企附近，行幾分鐘就到。食完飯，如果仲有時間，我哋就去飲杯茶。

Introduce phrases such as 一齊, 好耐冇見, 傾吓偈, 收工, and structures such as 先, 咗, 就, 如果…就…. These are sample materials, not a locked curriculum or a claim of native validation. Use full contextual Jyutping for every unit in the actual fixture. The final paragraph must also have an independent natural Mandarin reference and a labeled Hokkien reference (or an explicit unavailable state), plus a natural English translation.

### Mode 2 — Dialogue Builder

Start with one seed vocabulary item and progressively build a natural conversation between two speakers. Suggested progression:

| Stage | Content |
|---|---|
| 1 | Vocabulary item |
| 2 | Phrase and model sentence |
| 3 | Two turns, one per speaker |
| 4 | Six turns, three per speaker |
| 5 | Ten turns, five per speaker |
| 6 | Twenty turns, ten per speaker |

A turn is one speaker's utterance, not a visually wrapped line. Final dialogue must have exactly 20 ordered, alternating turns (A1, B1 … A10, B10) with stable IDs. Earlier dialogue stages should be literal prefixes of the final dialogue by default so repetition is genuine and previous audio can be reused. Design the full dialogue before revealing intermediate stages; avoid an early conversational conclusion that makes later additions artificial. The final stage must display/play the complete dialogue, not just the ten newly added turns.

Example progression — making dinner plans:

- Seed: 食飯. Phrase: 一齊食飯. Model sentence: 今晚一齊食飯呀？
- A1: 今晚一齊食飯呀？ / B1: 好呀，你想食乜嘢？
- A2: 不如食牛肉麵啦。 / B2: 好喎，我都好耐冇食喇。
- A3: 你幾點收工呀？ / B3: 我六點先收工。
- A4: 咁我哋約七點啦。 / B4: 七點喺邊度等呀？
- A5: 喺你屋企附近嗰間餐廳門口等啦。 / B5: 即係上次嗰間？
- A6: 係呀，就係嗰間。 / B6: 嗰間嘢成日好多人喎。
- A7: 唔緊要，我早啲去霸位咪得囉。 / B7: 好呀，唔該晒。
- A8: 食完飯不如去飲杯茶？ / B8: 睇吓到時幾點先啦。
- A9: 如果你攰，我哋下次先去都得。 / B9: 好呀，到時再算啦。
- A10: 咁就七點見啦！ / B10: 好，一陣見！

Every turn needs Cantonese text, Jyutping, natural English, Mandarin characters/Pinyin, Hokkien reference or unavailable state, and highlightable linguistic units. Each turn should be independently playable, and the full sequence should support continuous playback. Later implement role practice: learner selects A or B, app plays the other speaker's saved lines and waits for the learner to read/speak their own lines; record/assess those lines on request, allow skip, retry and adjustable pauses. Scripted practice is the first target; free-form conversation is optional future scope.

## 3. Pedagogical requirements

- Use spoken Hong Kong Cantonese rather than standard written Mandarin read with Cantonese pronunciation. Teach common forms such as 佢, 我哋, 喺, 冇, 唔, 嘅, 咗, 啦, 喎, 囉, with context. Choose register appropriate to the situation; identify slang, politeness, regional or potentially rude expressions rather than presenting all as interchangeable.
- Each stage explicitly identifies new learning points: new lexical items, phrase/chunk, grammar pattern, idiom/slang and/or pronunciation focus. Include meaning and concise usage explanation. Retain useful older material, and avoid forcing new slang into every single sentence.
- Generate coherent topics relevant to everyday life (food, family, errands, work, socializing, etc.). Let the learner choose topic, seed word or difficulty, or request an AI-selected lesson. Gradually recycle prior material based on history and estimated mastery; no fixed textbook curriculum required.
- Give natural English translations at every content level. On demand, distinguish a direct contextual gloss from a smoother whole-sentence translation; note when an idiom cannot be translated literally.
- Track exposure separately from mastery: encounters, successful recall, speaking attempts, last review, difficulty, user-marked confidence, recurring issues. Maintain separate vocabulary, grammar, colloquial-expression and pronunciation histories. A provider score is evidence, not an authoritative measure of mastery.
- A learner can advance without completing assessment, revisit earlier stages, hide reference material, and repeat freely. Prefer encouraging, specific feedback over unexplained numeric grades.

## 4. Contextual highlighting and translation (critical)

Chinese text must not be modeled as one character = one word. Use meaningful linguistic spans with context-aware readings and glosses. A span can be one character, a multi-character word, a phrase, an idiom, a construction, or the full clause.

Example: 我哋好耐冇見喇。

| Selectable text | Contextual Jyutping | Direct contextual English |
|---|---|---|
| 我哋 | ngo5 dei6 | we |
| 好耐 | hou2 noi6 | a long time |
| 冇見 | mou5 gin3 | haven't seen (each other) |
| 好耐冇見 | hou2 noi6 mou5 gin3 | haven't seen each other for a long time |
| 喇 | laa3 | sentence-final particle marking a changed/current situation here |

The selected phrase card also shows natural equivalent reference expressions where supported (e.g. Mandarin 好久没见, hǎojiǔ méi jiàn), and an optional constituent breakdown. Do not mechanically align every Hokkien/Mandarin character with Cantonese: equivalence is semantic and contextual. If a phrase gloss requires an implied subject/object, make that clear. Mark uncertain meanings or readings.

Implementation requirements:

- Generate a validated base segmentation for each Cantonese unit. Ordered tokens must concatenate to the exact display text (including punctuation and spaces if present). Preserve grapheme boundaries and original Unicode text.
- Store stable token IDs and occurrence-specific spans using start token index and end-exclusive token index (or stable IDs). Never locate a phrase using an ambiguous global substring search. Validate that all span text equals its referenced tokens, and all readings match that occurrence. Overlapping/nested phrases are allowed. Use grapheme-safe conversion to Swift attributed string ranges; do not mix byte, UTF-16 and character offsets.
- Offer single-tap meaningful default word/chunk, plus long-press or selection handles (or explicit expand/shrink controls) for a larger contiguous range. Provide a context panel/popover; no mandatory network call for precomputed spans. Support arbitrary multi-token selections with a cached contextual lookup or optional AI request; while offline show local breakdown and indicate if a contextual translation is unavailable. No network on ordinary taps when data is present.
- Distinguish newly introduced material, user selection, and pronunciation feedback with separate visual styles. Accessible text/labels must not rely on color alone. Keep text readable with large fonts and landscape/portrait layouts.
- Optional discontinuous grammar patterns can link related occurrences (e.g. 如果…就…); render separate linked spans rather than inventing a contiguous match.
- Test repeated strings at different positions, punctuation, particles, overlapping spans, long sentences, and selections across visual line wraps. Include an offline test of 好耐冇見 plus individual components.

## 5. Interface and navigation

Native SwiftUI, iPad-first, responsive to landscape, portrait and multitasking. Start with clean system typography, scalable text, and restrained color. Use iPad's space for Cantonese on the main panel, with Mandarin/Hokkien as subordinate stacked side panels when width permits; on compact layouts place references below. English meaning remains easy to access. Reference panels and each script/romanization should be independently hideable; persistent settings.

Primary screens:

- Home/library: select mode, start/generate lesson, saved lessons, resume stage, topic/difficulty/seed controls; offline status.
- Lesson: stage indicator and navigation, prominently displayed traditional Cantonese and aligned Jyutping, English meaning, references, new learning points, contextual selection, playback and practice controls.
- Dialogue: distinguish speakers, play individual turns or full dialogue, optionally choose speaker role. Keep the references attached to their corresponding turn; support collapse for readability.
- Practice: record, stop, listen to own recording, submit for assessment, show feedback, retry/skip, and compare with reference audio.
- History/review: previous lessons, vocabulary, grammar, slang and pronunciation notes. Settings: playback speed, voice/provider (where available), display toggles, audio storage, usage/budget, privacy, backup/export.

Audio and mic controls must perform the advertised action once implemented. Mock provider states must be unmistakably labeled. Show loading, unavailable, offline, permission denied and retry states. Never show fabricated scores as real results.

## 6. Lesson generation and data validation

Use a configurable currently supported OpenAI text model with Structured Outputs (or equivalent validated schema). Prefer one complete structured lesson generation request, then deterministic stage assembly and reuse. Keep generation separate from speech generation and assessment. Use typed decoding, local validation, bounded retries and explicit error states. Do not show broken or invented fields as valid. JSON schema conformance alone does not prove linguistic accuracy.

Inputs: mode, difficulty, topic, seed if specified, locale/style, target length, previously encountered/review-due material, user preferences and curriculum constraints. Send only relevant learning-history summaries, not unrelated user information. Save model ID, prompt version, schema version, created timestamp, and validation status.

Proposed logical model (implementation can evolve; keep stable IDs and schema versioning):

```text
Lesson { id, schemaVersion, mode, title, topic, difficulty, seedUnitID,
         units[], stages[], learningPoints[], generationMetadata }
Stage { id, index, kind, unitIDs[], newLearningPointIDs[] }
ContentUnit { id, kind, speakerID?, cantoneseText, jyutping, englishNatural,
              mandarin { simplifiedText, pinyin, status },
              hokkien { traditionalText?, romanization?, orthography?, dialect?,
                        status, sources[], notes? },
              tokens[], spans[], learningPointIDs[] }
Token { id, text, jyutping?, contextualGloss? }
Span { id, startTokenIndex, endTokenIndexExclusive, surfaceText, jyutping,
       contextualEnglish, literalGloss?, explanation?, register?,
       mandarinEquivalent?, hokkienEquivalent?, learningPointIDs[] }
LearningPoint { id, type, expression, reading?, meaning, explanation, register? }
AudioAsset { id, cacheKey, unitID?, provider, model, voiceID, locale,
             promptVersion, contentHash, relativeFilePath, format, duration,
             createdAt, validationStatus }
PracticeAttempt { id, lessonID, unitID, createdAt, relativeRecordingPath?,
                  provider?, assessmentStatus, evidence?, feedback?, selfRating? }
LearningHistory { learningPointID, exposureCount, practiceCount, lastSeen,
                  lastPracticed, confidence, reviewDue?, evidenceSummary }
```

Content units are immutable/versioned when edited; references and stage membership use IDs. The paragraph may be represented by an ordered collection of sentence IDs and a full-paragraph view/audio asset. Reuse the same IDs for repeated material. Dialogue uses exactly two speaker IDs. Field names are illustrative, not an imposed API contract. Use explicit `verified`, `draft`, `unavailable` or other well-defined status values; do not equate model-generated confidence with external verification. No null/empty ambiguity or dummy translation. If Hokkien is unavailable, retain the rest of the lesson.

Validation tests: stage count/type and references, no missing/duplicate IDs, cumulative material, exact dialogue turn count and alternation, paragraph count, Cantonese/Jyutping alignment (account for punctuation, numbers, English code-switching and legitimate variants), Mandarin/Pinyin alignment, Hokkien dialect/orthography labeling, all highlight span ranges and strings, valid Unicode and bounded content size. Test malformed, partial, refused and rate-limited provider responses. Use independent linguistic spot-checks/evaluations, not only schema validation.

## 7. Cantonese audio generation and offline playback

### Provider evaluation before commitment

OpenAI audio is the preferred initial candidate because the owner likes natural Hong Kong Cantonese in ChatGPT live conversation, but the app must not assume that the exact consumer voice (e.g. Arbor) is exposed by API or that another API voice has equivalent pronunciation. Compare currently available OpenAI Realtime/Live options and a documented Cantonese-specific TTS alternative such as Azure `zh-HK` voices. Select the best natural, faithful HK voice based on listening tests rather than provider brand alone. Compare cost and supported file/stream outputs. Make provider/model/voice configuration replaceable.

As of Dec 1, 2026, OpenAI's public docs list Jan 6, 2027 retirement of legacy `tts-1`, `tts-1-hd` and `gpt-4o-mini-tts`, recommending `gpt-realtime-2.1-mini` for new speech integrations. Do not anchor a new architecture to those deprecated endpoints/models. Verify model entitlement, endpoint, current pricing, and any Live session billing rules before using real services. Do not rely on conversational estimates of credits, billing or voice access. The exact Cantonese output quality remains untested.

Build a small listening evaluation set with everyday colloquial expressions, six tones/minimal pairs, sentence-final particles, questions, natural rhythm, numbers and longer speech. Include the fixture sentence 我哋好耐冇見喇。, phrases such as 傾吓偈 and 唔該晒, and dialogue turns. Ask the owner/fluent speakers to evaluate dialect authenticity, tone accuracy, pronunciation, pacing, exact text fidelity and consistency. Reject Mandarin drift, unintended translation, omissions, additions or commentary. If two voices are used, validate both and keep speaker mapping stable. Clearly label synthetic audio in the app.

### Audio storage and cache behavior

- Generate the exact Cantonese content at natural rate once on demand. Keep individual words/phrases, sentence and dialogue turn assets; for full paragraphs prefer a separate naturally connected recording when needed (sequential sentence playback is an acceptable fallback and should be labeled). Do not generate Mandarin or Hokkien audio.
- Capture actual provider audio bytes. When streaming, assemble audio chunks with the documented sample rate, channels and encoding, finalize a playable file (e.g. WAV, AAC/M4A), validate duration and file integrity, then atomically move into storage. Never save a partial result as successful.
- Cache key includes exact normalized Cantonese text (normalization must not change lexical identity), locale, provider, model/version, voice ID, generation instruction version and format settings. Playback speed is NOT part of the key. Reuse unchanged recordings across lessons/stages. Concurrent identical requests should deduplicate.
- Persist downloaded lesson audio in app-managed Application Support or Documents rather than purgeable temporary/Caches storage; store relative file paths. Provide storage usage, explicit delete/regenerate and optional export/backup. Do not automatically delete saved audio or learner history. Local data survives normal app relaunch and should survive same-identity update/signing refresh; uninstall, device loss or bundle ID changes may destroy access. Test updates and export/restore rather than promising permanent retention.
- Cached playback never makes a generation or network request, including speed changes, replay, loops, pauses and full dialogue sequencing. Missing audio displays a generation request option; no silent substitution with Mandarin/system speech. In-flight generation supports cancellation, bounded retries and no surprise duplicate paid calls.

### Adjustable playback speed (owner clarification)

AVFoundation `AVAudioPlayer` supports pitch-preserving playback rates 0.5–2.0 with `enableRate = true` before playback. Use a proposed learner range 0.5–1.5x, with 0.1 or 0.05 increments or common presets (0.5/0.75/1.0/1.25/1.5). Use one saved audio file; no new TTS call and no need to create five separate files. The 20-second original plays in approximately 26.7 seconds at 0.75x. Keep playback and recording sessions coordinated through AVAudioSession; interruption/route handling; test on physical iPad. If exact range looping, synchronization, or better stretch quality becomes necessary, evaluate AVAudioEngine/AVAudioUnitTimePitch instead. Preserve pitch, not merely sample rate; verify tone intelligibility at slower speeds, especially 0.5x. Allow optional purpose-generated learner-speed recording only as an explicit later action if native-speed stretching is unsatisfactory. Do not change the original source file.

Suggested minimal pattern (illustrative, not production code):

```swift
let player = try AVAudioPlayer(contentsOf: localAudioURL)
player.enableRate = true
player.rate = 0.75
player.prepareToPlay()
player.play()
```

Provide play/pause, replay, speed selection, per-unit repeat, and sequential full lesson/dialogue playback. Later add looping selected sentence/phrase, adjustable dialogue practice pause, and synchronized highlights only when timing alignment is validated. Never fake timestamps.

## 8. Speaking practice and pronunciation assessment

Cantonese only. At every stage, let learner hear the reference, record themselves using the iPad mic, stop/cancel, replay locally, and optionally submit the recording for assessment. For paragraphs/dialogue, permit sentence/turn-by-turn recording as well as the full passage where provider limits allow. Store attempt data locally; retaining raw recordings is opt-in or configurable. Explain when audio is sent to a cloud service. Provide permission handling, input route and interruption handling; stop playback before recording by default to avoid reference audio contaminating results.

Evaluate Azure Speech pronunciation assessment `zh-HK` first, with OpenAI audio/transcription as optional supporting tools. Microsoft documents `zh-HK` support but detailed phoneme naming, syllable grouping and prosody capabilities are locale-dependent. Do not promise tone-by-tone diagnosis or English-only metrics for Cantonese. A matching transcript is not proof of correct tones. Only display provider-supported metrics, alignment and evidence. Use a provider abstraction and explicit unavailable/error states; an offline learner can record/replay but cannot receive cloud feedback until online. Do not automatically upload queued recordings without a user action or a clearly enabled preference.

Feedback should identify words/segments worth repeating when supported, explain target readings and tone patterns with confidence qualifiers, provide listen/retry controls, and avoid invented precision. Start with supported overall accuracy, fluency, completeness and word-level feedback where verified; retain metric names and provider provenance. Treat phonetic/tonal feedback as experimental until evaluated. For long passages respect provider limits and report separate segments rather than combining incompatible scores. Record calibration/evaluation with fluent-speaker samples and deliberately incorrect syllables/tones. A possible later tone analysis research path is forced alignment plus F0 contour extraction with speaker-normalization and native validation; no automatic implementation requirement now.

## 9. Philippine Hokkien text research (no audio)

Keep this as an independent research track that does not block the Cantonese MVP. Start by inspecting the actual Lannang Orthography manual (third edition, Sept 12, 2024), pronunciation guide as orthographic reference, dictionary entries and authentic sentence examples. Investigate HokkienHub, Ahmami and LanCorp; check rights/terms for access, reuse, storage, embeddings, redistribution, and any model training. Do not scrape against terms, assume the whole corpus is Philippine Hokkien, or use unlicensed data to train a model. Lánnang-uè includes Tagalog/English and other influences; distinguish traditional Philippine Hokkien vocabulary from modern mixed speech. Default to Philippine Hokkien unless the owner later chooses a mixed register.

Preferred pipeline: existing text model + resource-grounded retrieval/dictionary + explicit grammar and spelling rules + contextual validation. Build a small versioned lexicon/lookup and orthography validator where permitted; distinguish citation tones from surface tones/tone sandhi in the chosen orthography. Record provenance and known ambiguities; use natural equivalent translations, not literal Cantonese character conversion. A fine-tuned/custom model is optional research only if evidence shows it would outperform the grounded pipeline, sufficient permitted data exists, and current service support/cost is confirmed. Do not promise model training or fine-tuning availability. No Hokkien TTS in this scope.

Evaluation: compile a small independently reviewed test set of vocabulary, short phrases, questions, dialogue and paragraph sentences; include dialect distinctions, pronouns, particles, tone conventions and meaning fidelity. Seek owner/native review where possible. Keep held-out examples separate from model prompts/training. Report exact known error types and coverage, not self-rated confidence alone. Gate the Lannang label on sufficient accuracy.

Fallback hierarchy:

1. Philippine Hokkien + Lannang Orthography, if validated sufficiently.
2. Philippine Hokkien + POJ, if dialect content is reliable but Lannang spelling is not.
3. Clearly labeled general Southern Min/Taiwanese Hokkien + POJ, if Philippine equivalents cannot be established and a reliable general fallback exists. Never label it Philippine Hokkien by default.
4. Explicitly unavailable/unverified Hokkien field if neither reference can be generated reliably. Let the owner hide it. Do not present guesses as teaching facts.

Use traditional characters where attested/appropriate. Hokkien is not required to have an exact character-for-character rendering. Handle romanization-only words and code-switching honestly. Preserve source/dialect/orthography metadata per unit/span. No fake native Hokkien fixture labels; draft sample reference content must be marked clearly.

## 10. Proposed technical architecture

- **iPad:** SwiftUI native application, SwiftData (or justified compatible local persistence), AVFoundation, URLSession, dependency injection for testable providers, Swift concurrency. Keep UI, domain models, persistence, audio, providers and validation separate. Prefer few dependencies.
- **Backend:** thin private service for live provider requests, optionally on Windows for early LAN testing, then authenticated HTTPS hosting if needed for use away from home. No backend required for mock fixtures or cached playback. Choose Python/FastAPI or another small stack after inspecting environment; document choice. Proxy text generation, speech generation, assessment; expose typed results and usage metadata, validate inputs and bound work. Do not embed provider master keys in the iPad binary. An authenticated personal deployment can be considered later; do not open an unauthenticated public endpoint. For temporary LAN testing use local network permission and narrowly scoped dev settings if needed; no global ATS disable in release builds.
- **Storage:** local lesson and progress database, persistent audio files, schema migrations, export/import with integrity checks. Avoid absolute developer-machine paths in source. Keep fixtures small and license-compliant. Store app cache IDs and metadata separately from user data, so a failed generation or provider switch does not lose previous work.
- **Providers:** `LessonGenerating`, `CantoneseAudioGenerating`, `PronunciationAssessing`, `HokkienReferenceProviding` (names illustrative). Implement mock/test versions first. Separate transport, configuration and cache so API model changes do not require a curriculum/UI rewrite. Add capability flags for unsupported assessment metrics and explicit error results.
- **Security:** use server-side secrets/env configuration or proper secret store; never commit keys, tokens, Apple credentials, SideStore pairing files, recordings or private lessons. Use `.gitignore`, `.env.example` containing only variable names, redacted logs. No paid calls, cloud deployment, public repo, third-party data upload or account changes without owner authorization. If discussing API credentials, use secure setup guidance, not chat plaintext or repository files. Use HTTPS for remote traffic. Avoid excessive data collection. Expose delete and export options.
- **Usage:** budget controls with owner-configurable cap, confirmation/estimate before expensive batches, provider-reported usage logs where available. Distinguish generation, new assessment and local replay (zero new cloud calls). Stop any Live/Realtime session as soon as its authorized task finishes. No always-on sessions, polling or automatic regeneration. Do not assume any monthly credits are available until confirmed. Offline: saved lesson, reference text, selection data and cached audio available; new cloud generation/assessment clearly unavailable.

Suggested repository layout (may adjust based on actual tooling):

```text
CantoLearning/
  AGENTS.md
  PROJECT_SPEC.md
  START_HERE.md
  README.md
  docs/DECISIONS.md
  docs/STATUS.md
  docs/INSTALL_IPAD.md
  docs/LANGUAGE_EVAL.md
  ios/                       # SwiftUI app and tests, project or generator config
  fixtures/                  # versioned sample lessons and test data
  backend/                   # private service, later
  research/hokkien/           # resource inventory, evaluation notes; licensed data only
  .github/workflows/          # macOS build/test/package CI
  .gitignore
```

## 11. Windows → GitHub → iPad deployment

The owner uses `CantoLearning/`. Develop using Codex local workspace on Windows. Do not try to install/run Xcode on Windows. Inspect installed git, tools, repo status and actual iPadOS compatibility. Establish reproducible Xcode project files; consider XcodeGen on macOS runner if project generation is simpler than maintaining a hand-written pbxproj. Pin/document tested versions and use current GitHub runner/Xcode combinations rather than stale assumptions. Keep tests runnable by macOS CI. Windows may validate JSON, backend and non-Apple code but cannot certify SwiftUI compilation.

GitHub Actions macOS runner: private repository (owner approves creation/push); build/test on available simulator, compile device `.app` for arm64 with suitable signing configuration for sideloading, package `Payload/CantoLearning.app` in `.ipa` if compatible with current SideStore instructions. Upload build artifacts privately; document actual workflow commands and logs. An unsigned build is not directly installable until signing; verify exact packaging/signing path, do not claim success from a zip alone. Avoid unsupported entitlements for free signing; keep bundle identity stable. Use a provisional unique bundle ID and confirm before first install. No Apple credentials in CI by default.

SideStore handles signing/installation/refresh subject to current setup and Apple limitations. Use current official installation instructions; free signing commonly requires refresh within seven days. Device setup, Apple account authentication, pairing, VPN/developer mode/trust and physical installation are owner actions as needed. Do not store pairing files or secrets in repo. Confirm installation, launch and same-bundle update without losing audio/history. Actual iPad testing is mandatory for microphone, local playback, UI rotation, permissions and retention. GitHub CI success is not equivalent to successful sideloading. If SideStore path fails, report the exact blocker and evaluate alternatives with the owner; do not silently replace native app with a web app.

## 12. Phased delivery and acceptance gates

### P0 — Reproducible native foundation (first Codex task)

Read workspace; preserve existing files; initialize local structure if empty. Create a minimal native SwiftUI project, mock providers, sample lesson fixtures for both modes, home/library and stage navigation. Implement contextual multi-token highlight selection and reference display with honest draft/unavailable Hokkien. Add local persistence and a macOS build/test/package workflow, with setup/install docs and tests. Aim to compile and launch on the iPad as early as possible; no paid API or production service needed. If audio sample is not available with clear rights, provide an explicit unavailable state, not fake Cantonese. Offline audio testing may use a neutral test tone or separately owner-approved sample (not labeled as a language reference). Record what is implemented vs stubbed. If CI cannot be run without credentials/network/repo, deliver reproducible configuration and state not yet compiled. See `START_HERE.md` for first task.

### P1 — Lesson engine

Validated versioned schema, both cumulative modes, structured generation through backend, new material cards, highlight caching and learning history inputs. Live text model test only after owner approves budget/access. Full paragraph (one) and full dialogue (10 lines per speaker) accepted; every displayed unit has consistent Cantonese/Jyutping/English/Mandarin and labeled Hokkien status. Malformed responses handled gracefully.

### P2 — Cantonese voice and playback

Evaluate real Cantonese provider candidates with owner-approved sample generation. Save genuine audio, dedup by cache key, replay offline at different rates, loop/sequence, regenerate intentionally. Build a provider report with listening results/costs/limitations. No additional generation on replay or speed change. Retain audio across restart and signing update. No Mandarin/Hokkien audio.

### P3 — Recording and assessment

Native mic capture, local replay, permission/cancel flows; validate `zh-HK` assessment on real examples. Per-stage or per-turn feedback with supported metrics only; offline and error behavior; role practice. User can advance/skip regardless of scores. Do not claim accurate tone diagnosis without evaluation.

### P4 — Adaptive learning and usability

Save exposure and practice history; recycle vocabulary/grammar/slang based on evidence; review queues and settings. Hide/show references and Jyutping; larger fonts, rotation and accessibility; export/import with integrity test. Improve lesson content from owner feedback. Optimize generation and audio storage.

### P5 — Hokkien reference research (parallel when appropriate)

Resource/rights inventory, verified lexicon and examples, orthography validation, held-out evaluation, compare grounded model and POJ fallback. Implement strongest honest available reference, document coverage, and consider optional model adaptation if justified. Do not delay P0–P4 for this research or build Hokkien audio.

### Cross-cutting acceptance checklist

- [ ] Native app build/test result documented (actual result, not assumed); device install/launch verified by owner.
- [ ] Word → phrase → sentence → connected sentences → exactly one paragraph; no forced perfect-score gate.
- [ ] Dialogue grows cumulatively to 20 turns (10 each) and shows all lines at final stage.
- [ ] Cantonese prominent; natural Mandarin and Hokkien references not literal character conversions; English meanings at every stage.
- [ ] Traditional Cantonese and Jyutping complete; simplified Mandarin and Pinyin complete; Hokkien labels distinguish dialect, orthography and verification state.
- [ ] Contextual selections can expand from individual word to multi-character phrase/whole clause; correct occurrence highlighted; cached gloss works offline.
- [ ] Cached Cantonese audio persists, replay/speed changes use zero network calls; pitch-preserving rate works on device. No Mandarin/Hokkien audio controls.
- [ ] User can record, replay, assess, skip/retry, and distinguish real assessment from mocks/unavailable states; no fabricated tone scores.
- [ ] Stable IDs, local history, error states, no data deletion on normal update, backup/export plan tested before relying on it.
- [ ] No leaked secrets/credentials; cost controls and cloud-upload consent; no automatic recurring paid calls.

## 13. Outstanding decisions / risks

Confirm during implementation, not required to start P0:

- Actual iPad model/OS, deployment target, preferred UI layout refinements and provisional bundle ID.
- Private GitHub repository setup, exact macOS runner/Xcode/signing workflow and physical SideStore installation. No repository creation/push or account action has occurred in this handoff.
- Voice provider and distinct dialogue voices: actual HK pronunciation, supported API/model, cost and file capture must be tested. Exact ChatGPT voice parity not established.
- Assessment provider's true zh-HK granularity and accuracy, especially tone feedback. A native speaker evaluation is essential before treating scores as authoritative.
- Hokkien corpus rights, dialect coverage, accuracy of Lannang Orthography and POJ fallback. No custom model has been trained or validated.
- Backend hosting, authentication and whether away-from-home generation is required. Local playback must work regardless.
- Budget, provider API access and approved testing spend. Any earlier estimates of API credit or billing are not authorization to spend.

## 14. Reference links (checked or starting points)

Official documentation checked Dec 1, 2026 where noted. Recheck at implementation because APIs and signing workflows change.

- Apple AVAudioPlayer playback rate (pitch-preserving, 0.5–2.0): https://developer.apple.com/documentation/avfaudio/avaudioplayer/rate
- OpenAI Structured Outputs: https://developers.openai.com/api/docs/guides/structured-outputs
- OpenAI speech API migration notice: https://developers.openai.com/api/reference/resources/audio/subresources/speech/methods/create
- OpenAI deprecations: https://developers.openai.com/api/docs/deprecations
- OpenAI Realtime server events / audio configuration: https://developers.openai.com/api/reference/resources/realtime/server-events
- Azure language support incl. zh-HK TTS/assessment: https://learn.microsoft.com/en-us/azure/ai-services/speech-service/language-support?tabs=pronunciation-assessment
- Azure assessment features/locale limitations: https://learn.microsoft.com/en-us/azure/ai-services/speech-service/how-to-pronunciation-assessment
- GitHub hosted runner reference (recheck current versions): https://docs.github.com/en/actions/reference/runners/github-hosted-runners
- SideStore installation instructions: https://docs.sidestore.io/docs/installation/install.html
- Lannang Orthography Third Edition (Gonzales & Lim, 2024): https://www.lannangarchives.org/orthography
- Hokkien research starting points (verify actual access, coverage and license before use): https://www.lannangarchives.org/ ; https://www.ahmami.org/ ; https://doi.org/10.7302/5891
