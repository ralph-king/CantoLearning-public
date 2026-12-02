# Start here — first Codex task

## Setup for the owner

1. Open the local folder `CantoLearning/` in Codex in the ChatGPT desktop app (or the local Codex environment available on Windows).
2. Extract this handoff directly into the project folder. At the root you should have `PROJECT_SPEC.md`, `AGENTS.md`, and `START_HERE.md`. If files with these names already exist, review/merge rather than overwriting existing work.
3. Start a new Codex task with the prompt below. Keep initial work local. The owner will handle any required GitHub authentication, external service access, device setup and signing actions later.

## Paste this prompt into Codex

> You are the lead developer for my personal native iPad app, CantoLearning. Work locally in `CantoLearning/`. Read `PROJECT_SPEC.md`, `AGENTS.md`, and `START_HERE.md` first. Those are the product requirements and working rules. Inspect the actual workspace and existing files, then begin P0 (reproducible native foundation). Do not just return a plan: implement the first useful vertical slice, run all feasible tests, and document results. Keep the initial build independent of live API credentials. If a Mac runner, GitHub access, or physical iPad action is needed, prepare the reproducible steps/workflow and report the precise blocker; don't claim an unrun build passed. Do not push to a remote, make paid calls, or deploy services without my authorization. Preserve existing work. Follow the acceptance criteria in START_HERE.md and finish by telling me exactly what was built, what has been tested, what is not yet verified, and what I need to do next.

## P0 implementation scope and order

1. Inspect actual folder, git status, Windows environment, and tools. Create only missing folders/configuration. Initialize local git if appropriate; keep all work private and local unless authorized otherwise. Add `.gitignore` and documentation before secrets/data are introduced.
2. Create reproducible native SwiftUI app/project generation config and test targets. Choose a proposed deployment target compatible with SwiftData and actual available iPadOS/Xcode; record assumptions. Keep the project buildable on a macOS runner. Add a clear macOS GitHub Actions build/test and device `.ipa` packaging workflow for the later approved remote run. Confirm runner image/Xcode and sideload requirements using current official docs.
3. Implement typed lesson, content-unit, stage, contextual-span, and reference models. Bundle two sample lessons using the examples from `PROJECT_SPEC.md`. Complete required Cantonese/Jyutping/English and Mandarin/Pinyin fields, validate fixture structures, and label provisional Hokkien honestly. Include the full 20-turn dialogue and one final paragraph; use stable cumulative IDs. Use mock lesson provider, not a paid service.
4. Build a native home/lesson navigation vertical slice for both modes: stage progress, primary Cantonese, readable Jyutping and English, compact/collapsible reference panels. Allow next/previous without assessment gate. Implement meaningful multi-token phrase highlighting, direct contextual gloss and at least one way to expand/shrink the selected span. Make UI usable in iPad landscape and portrait. Prefer functioning controls over decorative mocks.
5. Implement local lesson/settings/progress persistence or a minimal real persistence layer with documented migration path. Add a local audio player abstraction with rate setting (0.5–1.5x proposed) and deterministic cache keys excluding playback speed. Use only licensed/approved sample audio or a labeled non-language test fixture; show an explicit unavailable state for absent Cantonese audio. Recording and cloud assessment can be deferred to their phase; never display fake feedback as real. If the slice cannot fit in one task, prioritize schema, navigation, highlight interaction and reproducible native build first, document the exact remaining P0 work.
6. Add tests for cumulative stages, 20 alternating dialogue turns, final paragraph count, span bounds/overlaps/repeated occurrences, offline data, persistence, cache dedup/rate behavior as applicable, and error cases. Execute feasible local tests. Do not pretend the iPad app compiled on Windows. If authorized CI access is available, use it; otherwise document the exact first remote build steps and expected artifacts.
7. Create `README.md`, `docs/STATUS.md`, `docs/DECISIONS.md`, and `docs/INSTALL_IPAD.md`. Explain local development, first remote build, build artifact retrieval, official SideStore setup, device installation, same-bundle updates and what must still be validated. Do not ask for an API key until reaching a live-integration phase.

## First milestone acceptance criteria

- Native SwiftUI codebase exists, with reproducible macOS project/build/test configuration.
- Both lesson modes can be navigated using complete bundled examples; the full final stage is visible.
- Cantonese is visually primary. Mandarin and Hokkien are references only, with Hokkien status/dialect/orthography visible and no reference-language audio features.
- Multi-character and multi-token contextual selection works on fixture content, including `好耐冇見` as a phrase and constituent spans. Direct English gloss is shown, independent of whole-sentence translation.
- Progress/settings persisted where implemented; local audio speed control is real if test audio exists and is clearly labeled. No API access required for fixture navigation or cache playback.
- Local tests/results documented; macOS CI/IPA and iPad install are separate verification gates. An unexecuted workflow is not a successful build.
- No private keys, paid cloud calls or unauthorized remote changes. Explain decisions and remaining blockers.

After P0, ask the owner to verify the native installation and UI before scaling up the live lesson engine. Hokkien resource research can be parallelized later, but must not block the core Cantonese app.
