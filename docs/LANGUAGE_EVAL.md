# Fixture language review

Status: **draft, not independently native-speaker validated** (2026-12-01).

The Cantonese sentences come from the owner's `PROJECT_SPEC.md` examples. The added Jyutping, English glosses, segmentation and Mandarin references were authored for this local P0 fixture. No external corpus, paid model, audio or restricted material was used. The bundle contains 31 unit records (29 unique IDs), including composed paragraph units and shared seed/phrase records.

## Completed structural checks

- Exact token concatenation and grapheme boundaries; tone-number Jyutping notation and Han-token syllable counts.
- Full-unit reading equals ordered token readings; each span's reading/text matches its exact occurrence.
- Complete nonempty English, Mandarin text and Pinyin for every unit; exact references retained when dialogue turns repeat.
- Nested 好耐冇見 plus 好耐/冇見, particles and punctuation; repeated 我哋 occurrences remain distinct.
- Hokkien always explicitly unavailable, without invented Philippine/Lannang/POJ labels.

These checks cannot establish pronunciation, naturalness, tone-sandhi conventions, Pinyin alignment or translation quality.

## Required human review before treating fixtures as teaching truth

1. A Hong Kong Cantonese speaker reviews all 20 turns and the paragraph, register, segmentation and contextual readings. In particular check 喇/啦, 呀/喎/囉, 傾吓偈, 嗰間嘢, 霸位咪得囉, syllabic 唔 and context-dependent 先.
2. Review whether the speaker-neutral English “my friend” preserves the context of 佢 and whether implied participants in 冇見 are clear.
3. Review natural Mandarin and Pinyin independently, including changed tones in 一起 and 一会儿 and neutral syllables. Mandarin is not produced by script conversion.
4. Confirm nested direct glosses and contextual reference equivalents, especially 好耐冇見 → 好久没见; inspect broader unglossed selections to ensure the UI reports unavailable context rather than inventing it.
5. Record corrections with unit/span ID, reviewer, date and reason. Before changing already-saved unit semantics, decide on revision IDs and explicit user-safe fixture migration.

Hokkien research is deferred. No Philippine Hokkien, mixed Lánnang-uè, general Southern Min, orthography or corpus claims are made by these fixtures.
