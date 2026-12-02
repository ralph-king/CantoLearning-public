// Pure contract validator shared by the service and portable tests; independent of Swift validation.
function canonical(value) {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object') return Object.fromEntries(Object.keys(value).sort().map(k => [k, canonical(value[k])]));
  return value;
}
const assert = {
  ok(value, message) { if (!value) throw new Error(message); },
  equal(a, b, message) { if (a !== b) throw new Error(message); },
  deepEqual(a, b, message) { if (JSON.stringify(canonical(a)) !== JSON.stringify(canonical(b))) throw new Error(message); }
};
const graphemes = new Intl.Segmenter('zh-HK', { granularity: 'grapheme' });
const chars = text => [...graphemes.segment(text)].map(s => s.segment);
const unique = values => values.every(v => typeof v === 'string' && v.length) && new Set(values).size === values.length;
const nonempty = value => typeof value === 'string' && value.trim().length > 0;
const statuses = ['draft', 'verified', 'unavailable'];
const reading = tokens => tokens.map(t => t.jyutping).filter(Boolean).join(' ');
const check = (value, message) => assert.ok(value, message);
function mandarin(ref) { check(ref && ['draft', 'verified'].includes(ref.status) && nonempty(ref.text) && nonempty(ref.pinyin), 'Mandarin text/Pinyin/status'); }
function hokkien(h) {
  check(h && statuses.includes(h.status) && nonempty(h.notes) && Array.isArray(h.sources), 'Hokkien status');
  check(h.sources.length <= 10 && h.sources.every(s => { try { return new URL(s).protocol === 'https:'; } catch { return false; } }), 'Hokkien sources');
  if (h.status === 'unavailable') check(['text', 'romanization', 'dialect', 'orthography'].every(k => h[k] == null), 'unavailable Hokkien claims');
  else {
    check([h.romanization, h.dialect, h.orthography].every(nonempty), 'Hokkien labels');
    check(!['poj', 'peh-oe-ji', 'tailo', 'lannang orthography'].includes(h.dialect.toLowerCase()), 'Orthography is not a dialect');
    if (h.status === 'verified') check(h.sources.length, 'Hokkien provenance');
  }
}
export function selection(unit, start, end) {
  check(Number.isInteger(start) && Number.isInteger(end) && start >= 0 && start < end && end <= unit.tokens.length, 'span bounds');
  return unit.tokens.slice(start, end);
}
export function validateLibrary(library) {
  check(library.schemaVersion === 1, 'library schema');
  check(Array.isArray(library.lessons) && library.lessons.length > 0 && library.lessons.length <= 100, 'lesson count');
  check(unique(library.lessons.map(l => l.id)), 'lesson IDs');
  const shared = new Map();
  for (const l of library.lessons) {
    check(l.schemaVersion === 1 && Number.isInteger(l.revision) && l.revision > 0, 'lesson version');
    check(['paragraph', 'dialogue'].includes(l.mode), 'mode');
    check([l.title, l.topic, l.difficulty].every(nonempty), 'lesson metadata');
    check(l.units.length > 0 && l.units.length <= 200 && unique(l.units.map(u => u.id)), 'unit IDs/count');
    check(unique(l.stages.map(s => s.id)) && unique(l.learningPoints.map(p => p.id)), 'stage/point IDs');
    const units = new Map(l.units.map(u => [u.id, u]));
    const points = new Set(l.learningPoints.map(p => p.id));
    for (const p of l.learningPoints) check([p.expression, p.meaning, p.explanation].every(nonempty), 'learning point fields');
    const seed = units.get(l.seedUnitID);
    check(seed && seed.kind === 'word', 'seed reference');
    for (const u of l.units) {
      if (shared.has(u.id)) assert.deepEqual(u, shared.get(u.id), 'shared unit integrity');
      shared.set(u.id, u);
      check(['word', 'phrase', 'sentence', 'passage', 'paragraph', 'turn'].includes(u.kind), 'unit kind');
      check([u.text, u.jyutping, u.english].every(nonempty) && chars(u.text).length <= 10000, 'unit required fields');
      check(u.tokens.length && unique(u.tokens.map(t => t.id)) && unique(u.spans.map(s => s.id)), 'token/span IDs');
      assert.equal(u.tokens.map(t => t.text).join(''), u.text, 'exact token text');
      assert.deepEqual(u.tokens.flatMap(t => chars(t.text)), chars(u.text), 'grapheme boundaries');
      assert.equal(reading(u.tokens), u.jyutping, 'unit reading');
      for (const t of u.tokens) {
        check(typeof t.text === 'string' && t.text.length > 0 && nonempty(t.gloss), 'token fields');
        check(/^[\p{P}\s]+$/u.test(t.text) || nonempty(t.jyutping), 'lexical reading');
        if (/^[\u4E00-\u9FFF]+$/u.test(t.text)) assert.equal(t.jyutping.split(' ').filter(Boolean).length, chars(t.text).length, 'Han/Jyutping syllable count');
        for (const syl of t.jyutping.split(' ').filter(Boolean)) check(/^[a-z]+[1-6]$/.test(syl), 'Jyutping notation');
      }
      mandarin(u.mandarin);
      hokkien(u.hokkien);
      const ranges = new Set();
      for (const s of u.spans) {
        const tokens = selection(u, s.start, s.end);
        check(!ranges.has(`${s.start}:${s.end}`), 'duplicate span range');
        ranges.add(`${s.start}:${s.end}`);
        assert.equal(tokens.map(t => t.text).join(''), s.text, 'span surface');
        assert.equal(reading(tokens), s.jyutping, 'span reading');
        check(nonempty(s.english) && s.learningPointIDs.every(id => points.has(id)), 'span gloss/reference');
        if (s.mandarin) mandarin(s.mandarin);
        if (s.hokkien) hokkien(s.hokkien);
      }
      for (let i = 0; i < u.tokens.length; i++) check(ranges.has(`${i}:${i + 1}`), 'offline token coverage');
    }
    for (const s of l.stages) {
      check(nonempty(s.title) && s.unitIDs.length && unique(s.unitIDs), 'stage fields');
      check(s.unitIDs.every(id => units.has(id)), 'stage reference');
      check(unique(s.newLearningPointIDs) && s.newLearningPointIDs.every(id => points.has(id)), 'learning point reference');
    }
    assert.deepEqual(l.stages.map(s => s.kind), l.mode === 'paragraph' ? ['word', 'phrase', 'sentence', 'connected', 'paragraph'] : ['word', 'phrase', 'dialogue', 'dialogue', 'dialogue', 'dialogue'], 'stage progression');
    assert.deepEqual(l.stages[0].unitIDs, [seed.id], 'seed stage');
    const phrase = units.get(l.stages[1].unitIDs[0]);
    check(phrase.kind === 'phrase' && phrase.text.includes(seed.text), 'phrase retains seed');
    if (l.mode === 'paragraph') {
      check(l.stages.every(s => s.unitIDs.length === 1), 'one unit per paragraph stage');
      const sequence = l.stages.map(s => units.get(s.unitIDs[0]));
      assert.deepEqual(sequence.map(u => u.kind), ['word', 'phrase', 'sentence', 'passage', 'paragraph']);
      check(sequence[2].text.includes(sequence[1].text) && sequence[3].text.startsWith(sequence[2].text) && sequence[4].text.startsWith(sequence[3].text), 'paragraph cumulative text');
      check(!/[\r\n\u0085\u2028\u2029]/u.test(sequence[4].text), 'one paragraph');
    } else {
      const final = l.stages.at(-1).unitIDs;
      check(final.length === 20, '20 turns');
      check(l.stages[1].unitIDs.length === 2 && l.stages[1].unitIDs[1] === final[0], 'model sentence ID reuse');
      const [a, b] = final.slice(0, 2).map(id => units.get(id).speakerID);
      check(nonempty(a) && nonempty(b) && a !== b, 'two speakers');
      final.forEach((id, i) => check(units.get(id).kind === 'turn' && units.get(id).speakerID === (i % 2 ? b : a), 'alternating speakers'));
      [2, 6, 10, 20].forEach((n, i) => assert.deepEqual(l.stages[i + 2].unitIDs, final.slice(0, n), 'exact prefix'));
    }
  }
  return { lessons: library.lessons.length, units: library.lessons.reduce((n, l) => n + l.units.length, 0), uniqueUnits: shared.size };
}
