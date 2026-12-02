import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';
export function database(path = ':memory:') {
  const db = new DatabaseSync(path);
  if (!db.prepare("SELECT name FROM sqlite_master WHERE name='generation_jobs'").get()) db.exec(readFileSync(new URL('../drizzle/0000_generation_jobs.sql', import.meta.url), 'utf8'));
  return { close: () => db.close(), prepare(sql) {
    const statement = db.prepare(sql);
    return { bind(...args) { return { first: async () => statement.get(...args) ?? null,
      run: async () => ({ meta: { changes: Number(statement.run(...args).changes) } }) }; },
      first: async () => statement.get() ?? null };
  } };
}
export const preferences = (mode = 'paragraph') => ({ requestID: '11111111-1111-4111-8111-111111111111', mode,
  topic: 'friends', difficulty: 'Beginner', seed: '', includeHokkien: true, reviewExpressions: [] });
export function sample(mode = 'paragraph') {
  const unit = (sentence = false) => ({ tokens: [
    { text: '朋友', jyutping: 'pang4 jau5', gloss: 'friend' },
    ...(sentence ? [{ text: '。', jyutping: '', gloss: 'punctuation' }] : []) ],
    english: sentence ? 'A friend.' : 'friend', mandarin: { text: sentence ? '朋友。' : '朋友', pinyin: sentence ? 'Péngyǒu.' : 'péngyǒu' },
    hokkien: { text: sentence ? '朋友。' : '朋友', romanization: sentence ? 'Pêng iú.' : 'pêng iú', dialect: 'Philippine Hokkien' },
    phrases: [], learningPoints: [{ expression: '朋友', category: 'vocabulary', meaning: 'friend', explanation: 'A person you know well.' }] });
  return { title: 'Test friends', seed: unit(), phrase: unit(), parts: Array.from({ length: mode === 'dialogue' ? 20 : 5 }, () => unit(true)) };
}
