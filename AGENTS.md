# CantoLearning — coding agent instructions

Read `PROJECT_SPEC.md` and `START_HERE.md` before editing. The project lives at `CantoLearning/` on the owner's Windows PC. Inspect the actual workspace, git status, tools and existing work before modifying anything. This is a local native iPadOS project, not a web app unless the owner explicitly changes direction. Owner decisions take precedence over proposed defaults.

## Non-negotiable product rules

- Cantonese is primary: authentic colloquial Hong Kong Cantonese, traditional characters, Jyutping, English meaning, audio and speaking practice. Mandarin is simplified + Pinyin and text only. Hokkien is text only: Philippine Hokkien + traditional characters where appropriate + Lannang Orthography if validated; POJ fallback with honest dialect and orthography labels. No Mandarin/Hokkien audio.
- Progressive exposure AND mastery: repeat prior content and add new vocabulary, grammar, idioms, slang and sentence patterns. No perfect-score gate.
- Paragraph Builder finishes at ONE paragraph. Dialogue Builder finishes at exactly 20 alternating turns, 10 per speaker, with earlier turns retained; final view includes the whole dialogue.
- Contextual highlighting/translation supports multi-character words, nested phrases, and expanded selections. Use occurrence-aware spans and Unicode-safe ranges; do not split Chinese into independent characters. Selected span shows direct contextual English, Jyutping, optional breakdown and appropriate reference equivalents.
- Cache genuine Cantonese audio persistently. Replay and pitch-preserving speed changes use the same file, with zero new cloud calls. Never substitute Mandarin or invent audio/assessment data. No provider-specific claims without testing.
- Mandarin/Hokkien references express natural equivalent meaning; do not mechanically convert scripts. Label draft/unavailable language references. POJ is not itself a dialect.

## Engineering workflow

- Keep changes small, testable and consistent with the phase plan. Implement a useful vertical slice rather than every planned feature at once. Mock providers first. Keep data models versioned and services injectable; preserve user data and stable IDs. No unnecessary dependencies.
- Native SwiftUI, local persistence (SwiftData preferred if target permits), AVFoundation, macOS CI. Windows does not run Xcode. Check current docs and tooling; record actual Xcode/runner versions. Test device build and signing/installation separately. Never claim tests passed if not run.
- Do not hardcode API credentials, model availability, current prices or voice quality. Verify current official docs, choose non-deprecated models, use a server-side secret boundary for live services, and redact logs. Do not embed master provider keys in the iPad app.
- No paid API calls, credential changes, public repository creation, pushing code to a remote, cloud deployments, or third-party data uploads without owner approval. Local development and safe local tests can proceed. Never commit secrets, SideStore pairing files, user recordings, private learning data or restricted corpus data. No actual recording upload until the owner explicitly chooses assessment/consents to it.
- No fabricated results. Differentiate implementation, mock, stub, untested, and verified. Provide useful failure states and preserve existing content. Do not delete files or rewrite unrelated work without explicit need/approval.
- Use official resources and respect licensing. Hokkien research must distinguish Philippine Hokkien, mixed Lánnang-uè, general Southern Min and orthographies; do not claim corpus access or model training without evidence. No model adaptation or dataset ingestion without rights and owner-approved scope.

## Tests and handoff after each task

- Run feasible local tests and macOS CI where authorized/available. Include validation of paragraph count, dialogue turns, exact reference integrity, nested span ranges and cache key behavior. Add tests for malformed inputs and offline/error states. Test native device-only functions on the iPad when available.
- Update `docs/STATUS.md` with completed work, test commands and results, what remains untested, blockers and next action. Update `docs/DECISIONS.md` for architectural choices or revised requirements. Do not silently change `PROJECT_SPEC.md`; record and seek owner direction on material product conflicts.
- Summarize the exact changes, paths, tests, important assumptions, required owner actions and the next small milestone. Be clear whether an `.ipa` exists and whether actual installation has been confirmed.
