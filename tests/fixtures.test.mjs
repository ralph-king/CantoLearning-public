import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { loadFixtures, validateLibrary, selection, fixtureURL } from '../tools/validate-fixtures.mjs';

test('both bundled lessons pass independent offline contract validation', () => {
  assert.deepEqual(validateLibrary(loadFixtures()), { lessons: 2, units: 31, uniqueUnits: 29 });
});
test('fixture generation is deterministic', () => {
  const before = readFileSync(fixtureURL, 'utf8');
  execFileSync(process.execPath, ['tools/build-fixtures.mjs']);
  assert.equal(readFileSync(fixtureURL, 'utf8'), before);
});
test('complete final dialogue preserves exact turn IDs and references', () => {
  const l = loadFixtures().lessons[1];
  const final = l.stages.at(-1).unitIDs.map(id => l.units.find(u => u.id === id));
  assert.equal(final.filter(u => u.speakerID === 'A').length, 10);
  assert.equal(final.filter(u => u.speakerID === 'B').length, 10);
  assert.equal(final.at(-1).text, '好，一陣見！');
  for (const s of l.stages.slice(2)) assert.deepEqual(s.unitIDs.map(id => l.units.find(u => u.id === id)), final.slice(0, s.unitIDs.length));
});
test('final paragraph retains supplied exact text and sentence count', () => {
  const l = loadFixtures().lessons[0], u = l.units.find(u => u.kind === 'paragraph');
  assert.equal(u.text, '今晚我想同朋友一齊食飯。我哋好耐冇見喇，所以想傾吓偈。佢六點先收工，我哋約咗七點見。間餐廳喺我屋企附近，行幾分鐘就到。食完飯，如果仲有時間，我哋就去飲杯茶。');
  assert.equal(u.text.match(/。/g).length, 5);
});
test('nested phrase and constituents have direct offline glosses at every cumulative occurrence', () => {
  const l = loadFixtures().lessons[0];
  for (const id of ['p.s2.v1', 'p.connected.v1', 'p.paragraph.v1']) {
    const u = l.units.find(u => u.id === id);
    const phrase = u.spans.find(s => s.text === '好耐冇見');
    assert.equal(phrase.english, "haven't seen each other for a long time");
    assert.equal(phrase.jyutping, 'hou2 noi6 mou5 gin3');
    assert.equal(phrase.mandarin.text, '好久没见');
    assert.equal(u.spans.find(s => s.start === phrase.start && s.end === phrase.start + 1).text, '好耐');
    assert.equal(u.spans.find(s => s.start === phrase.start + 1 && s.end === phrase.end).text, '冇見');
  }
});
test('repeated strings select different occurrences; punctuation is retained', () => {
  const u = loadFixtures().lessons[0].units.find(u => u.kind === 'paragraph');
  const occurrences = u.spans.filter(s => s.text === '我哋');
  assert.equal(occurrences.length, 3);
  assert.equal(new Set(occurrences.map(s => s.start)).size, 3);
  for (const s of occurrences) assert.equal(selection(u, s.start, s.end).map(t => t.text).join(''), '我哋');
  assert.equal(u.tokens.at(-1).text, '。');
});
test('arbitrary expanded range has component glosses without invented contextual translation', () => {
  const u = loadFixtures().lessons[0].units.find(u => u.id === 'p.s2.v1');
  assert.equal(u.spans.find(s => s.start === 1 && s.end === 6), undefined);
  assert.ok(selection(u, 1, 6).every(t => t.gloss));
});
test('validly tokenized paragraph breaks are rejected specifically at the paragraph gate', () => {
  const f = loadFixtures(), u = f.lessons[0].units.at(-1), start = u.tokens.length;
  u.tokens.push({ id: 'break', text: '\n', jyutping: '', gloss: 'test break' });
  u.spans.push({ id: 'break-span', start, end: start + 1, text: '\n', jyutping: '', english: 'test break', learningPointIDs: [] });
  u.text += '\n';
  assert.throws(() => validateLibrary(f), /one paragraph/);
});
test('split combining characters are rejected before range use', () => {
  const f = loadFixtures(), u = f.lessons[0].units[2];
  u.tokens[0].text = 'e'; u.tokens[1].text = '\u0301';
  u.text = u.tokens.map(t => t.text).join('');
  assert.throws(() => validateLibrary(f), /grapheme boundaries/);
});
const mutations = {
  'unknown library version': f => f.schemaVersion = 2,
  'unknown lesson version': f => f.lessons[0].schemaVersion = 8,
  'duplicate lesson ID': f => f.lessons[1].id = f.lessons[0].id,
  'duplicate unit ID': f => f.lessons[0].units[2].id = f.lessons[0].units[1].id,
  'dangling stage reference': f => f.lessons[0].stages[0].unitIDs = ['missing'],
  'dangling learning point': f => f.lessons[0].stages[0].newLearningPointIDs = ['missing'],
  '19 final turns': f => f.lessons[1].stages.at(-1).unitIDs.pop(),
  'nonalternating speakers': f => f.lessons[1].units[3].speakerID = 'A',
  'changed prefix ordering': f => f.lessons[1].stages[3].unitIDs.reverse(),
  'changed shared reference': f => f.lessons[1].units[0].mandarin.pinyin = 'wrong',
  'missing Mandarin Pinyin': f => f.lessons[0].units[2].mandarin.pinyin = '',
  'false Hokkien dialect': f => f.lessons[0].units[2].hokkien.dialect = 'POJ',
  'negative span': f => f.lessons[0].units[2].spans[0].start = -1,
  'empty span': f => f.lessons[0].units[2].spans[0].end = 0,
  'oversized span': f => f.lessons[0].units[2].spans[0].end = 900,
  'wrong span surface': f => f.lessons[0].units[2].spans[0].text = 'wrong',
  'wrong occurrence reading': f => f.lessons[0].units[2].spans[0].jyutping = 'gam1',
  'duplicate span range': f => f.lessons[0].units[2].spans.push({ ...f.lessons[0].units[2].spans[0], id: 'duplicate' }),
  'missing token gloss': f => f.lessons[0].units[2].tokens[0].gloss = '',
  'missing offline span': f => f.lessons[0].units[2].spans.shift(),
  'changed original Unicode': f => f.lessons[0].units[2].tokens[0].text += 'x',
  'missing lexical reading': f => { const u = f.lessons[0].units[2]; u.tokens[0].jyutping = ''; u.jyutping = u.tokens.map(t => t.jyutping).filter(Boolean).join(' '); },
  'two paragraphs': f => { const u = f.lessons[0].units.at(-1); u.tokens.at(-1).text += '\n\n另一段'; u.text = u.tokens.map(t => t.text).join(''); },
  'no lessons': f => f.lessons = []
};
for (const [label, mutate] of Object.entries(mutations)) test(`rejects ${label}`, () => { const f = loadFixtures(); mutate(f); assert.throws(() => validateLibrary(f)); });
test('malformed, partial, refusal and rate-limit payloads never become lessons', () => {
  assert.throws(() => JSON.parse('{'));
  for (const value of [{}, { refusal: 'unavailable' }, { error: { code: 'rate_limit' } }, { schemaVersion: 1, lessons: [{}] }]) assert.throws(() => validateLibrary(value));
});
