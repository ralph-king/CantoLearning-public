import test from 'node:test';
import assert from 'node:assert/strict';
import worker from '../worker/index.js';
import { assemble, schema, validateRequest } from '../worker/lesson.js';
import { database, preferences, sample } from './helpers.mjs';

const token = 'test-only-application-token-0123456789';
function setup(t, response) {
  const DB = database(); t.after(() => DB.close()); let calls = [];
  const env = { DB, APP_ACCESS_TOKEN: token, OPENAI_API_KEY: 'test-provider-key', MODEL_ID: 'test-model',
    INPUT_USD_PER_MILLION: '2', OUTPUT_USD_PER_MILLION: '10', TOTAL_BUDGET_USD: '1', MAX_JOB_USD: '0.35',
    providerFetch: async (url, options) => { calls.push({ url, options }); return response ? response(url, options) : Response.json({ id: 'resp_test', status: 'queued' }); } };
  const call = async (path, body, method = body ? 'POST' : 'GET', auth = true, extraHeaders = {}) => {
    const r = await worker.fetch(new Request(`https://example.test${path}`, { method,
      headers: { ...(auth ? { Authorization: `Bearer ${token}` } : {}), 'Content-Type': 'application/json', ...extraHeaders },
      ...(body ? { body: JSON.stringify(body) } : {}) }), env);
    return { code: r.status, body: await r.json() };
  };
  return { env, calls, call };
}
test('assembler preserves paragraph prefixes, exact full spans and punctuated draft Hokkien', () => {
  const l = assemble(sample(), preferences(), 'test');
  assert.equal(l.stages.length, 5);
  const p = l.units.find(u => u.kind === 'paragraph');
  assert.equal(p.text, '朋友。'.repeat(5));
  assert.equal(p.spans.find(s => s.end === p.tokens.length && s.start === 0).english, p.english);
  assert.equal(p.hokkien.status, 'draft'); assert.match(p.hokkien.romanization, /\.$/);
});
test('assembler retains 20 unique alternating turns with exact cumulative IDs', () => {
  const l = assemble(sample('dialogue'), preferences('dialogue'), 'test');
  const final = l.stages.at(-1).unitIDs;
  assert.equal(final.length, 20); assert.equal(new Set(final).size, 20);
  for (const [i, n] of [2, 6, 10, 20].entries()) assert.deepEqual(l.stages[i + 2].unitIDs, final.slice(0, n));
  assert.equal(l.units.filter(u => u.speakerID === 'A').length, 10);
});
test('malformed phrases, reading and unsupported requests are rejected', () => {
  const p = preferences(); assert.throws(() => validateRequest({ ...p, topic: 'x'.repeat(121) }));
  assert.throws(() => validateRequest({ ...p, requestID: '../../etc' }));
  const raw = sample(); raw.parts[0].phrases = [{ start: 0, end: 99 }];
  assert.throws(() => assemble(raw, p, 'test'), /bounds/);
  raw.parts[0].phrases = []; raw.seed.tokens[0].jyutping = 'peng2';
  assert.throws(() => assemble(raw, p, 'test'), /syllable/);
  assert.equal(schema('dialogue').properties.parts.minItems, 20);
});
test('uncertain or unpunctuated Hokkien becomes unavailable, never verified', () => {
  const raw = sample(); raw.parts[0].hokkien.romanization = 'Pêng iú';
  const l = assemble(raw, preferences(), 'test');
  assert.equal(l.units.find(u => u.kind === 'sentence').hokkien.status, 'unavailable');
  const disabled = assemble(sample(), { ...preferences(), includeHokkien: false }, 'test');
  assert.ok(disabled.units.every(u => u.hokkien.status === 'unavailable'));
});
test('authentication rejects before touching the provider', async t => {
  const { call, calls } = setup(t);
  assert.equal((await call('/api/lessons', preferences(), 'POST', false)).code, 401); assert.equal(calls.length, 0);
});
test('provider connectivity check uses an unbilled model GET and no reservation', async t => {
  const { call, calls } = setup(t, () => Response.json({ id: 'test-model' }));
  const result = await call('/api/provider-check');
  assert.equal(result.body.status, 'ready'); assert.equal(result.body.model, 'test-model');
  assert.ok(calls[0].url.endsWith('/models/test-model')); assert.equal(calls[0].options.method, undefined);
  assert.match((await call('/api/status')).body.message, /\$1.00/);
});
test('idempotency, conflict and single active job prevent duplicate paid POSTs', async t => {
  const { call, calls } = setup(t); const p = preferences();
  const results = await Promise.all([call('/api/lessons', p), call('/api/lessons', p)]);
  assert.ok(results.every(r => r.code === 200)); assert.equal(calls.length, 1);
  assert.equal((await call('/api/lessons', { ...p, topic: 'changed' })).code, 409);
  assert.equal((await call('/api/lessons', { ...p, requestID: '22222222-2222-4222-8222-222222222222' })).code, 429);
  assert.equal(calls.length, 1);
});
test('ambiguous provider failure retains budget and does not retry the same request', async t => {
  const { call, calls, env } = setup(t, () => { throw Error('offline'); }); const p = preferences();
  const first = (await call('/api/lessons', p)).body;
  assert.equal(first.status, 'failed'); assert.ok(first.reservedUSD > 0 && first.reservedUSD < 0.35);
  assert.equal((await call('/api/lessons', p)).body.reservedUSD, first.reservedUSD); assert.equal(calls.length, 1);
  env.TOTAL_BUDGET_USD = '0.15';
  assert.equal((await call('/api/lessons', { ...p, requestID: '22222222-2222-4222-8222-222222222222' })).code, 429);
});
test('completed jobs validate once, reconcile conservative usage, and replay offline', async t => {
  const { call, calls, env } = setup(t, (_url, o) => Response.json(o.method === 'POST' ? { id: 'resp_test' } : {
    status: 'completed', output: [{ type: 'message', content: [{ type: 'output_text', text: JSON.stringify(sample()) }] }],
    usage: { input_tokens: 100, output_tokens: 200 } }));
  const p = preferences(); await call('/api/lessons', p);
  const completed = await call(`/api/lessons/${p.requestID}`);
  assert.equal(completed.body.status, 'completed'); assert.equal(completed.body.reservedUSD, 0.00225);
  env.providerFetch = () => { throw Error('offline'); };
  assert.deepEqual((await call(`/api/lessons/${p.requestID}`)).body.lesson, completed.body.lesson);
  assert.equal(calls.length, 2);
});
test('malformed generated content is not saved and no retry occurs', async t => {
  const { call, calls } = setup(t, (_url, o) => Response.json(o.method === 'POST' ? { id: 'resp_test' } : {
    status: 'completed', output: [{ type: 'message', content: [{ type: 'output_text', text: '{"title":"invalid"}' }] }] }));
  const p = preferences(); await call('/api/lessons', p);
  const result = await call(`/api/lessons/${p.requestID}`);
  assert.equal(result.body.status, 'failed'); assert.equal(result.body.lesson, null);
  await call(`/api/lessons/${p.requestID}`); assert.equal(calls.length, 2);
});
test('cancel targets the original response, and private connection cannot be downloaded by app token', async t => {
  const { call, calls } = setup(t, (url) => Response.json(url.endsWith('/cancel') ? { status: 'cancelled' } : { id: 'resp_test' }));
  const p = preferences(); await call('/api/lessons', p);
  assert.equal((await call(`/api/lessons/${p.requestID}/cancel`, null, 'POST')).body.status, 'cancelled');
  assert.ok(calls[1].url.endsWith('/resp_test/cancel'));
  assert.equal((await call('/connection.json')).code, 404);
});
test('provider quota errors are distinguished from transient rate limits without retries', async t => {
  const { call, calls } = setup(t, (_url, o) => Response.json(o.method === 'POST' ? { id: 'resp_test' } : {
    status: 'failed', error: { code: 'credit_balance_exhausted', message: 'not copied to the app' } }));
  const p = preferences(); await call('/api/lessons', p);
  const result = await call(`/api/lessons/${p.requestID}`);
  assert.match(result.body.message, /API billing or quota/); assert.ok(result.body.reservedUSD > 0);
  await call(`/api/lessons/${p.requestID}`); assert.equal(calls.length, 2);
});
test('provider requests use manual redirects and a bounded output allowance', async t => {
  const { call, calls } = setup(t); await call('/api/lessons', preferences());
  assert.equal(calls[0].options.redirect, 'manual'); assert.equal(JSON.parse(calls[0].options.body).max_output_tokens, 12000);
});
test('request-specific reservation fits remaining budget without releasing previous reservations', async t => {
  const { call, env } = setup(t);
  await env.DB.prepare("INSERT INTO generation_jobs (id,request_hash,request_json,status,reserved_micro,created_at,message) VALUES (?,?,?,?,?,?,?)")
    .bind('legacy', 'test', '{}', 'failed', 800000, new Date().toISOString(), 'Earlier retained reservations').run();
  const result = await call('/api/lessons', preferences());
  assert.equal(result.code, 200); assert.equal(result.body.status, 'queued');
  assert.ok(result.body.reservedUSD <= 0.20);
  const old = await env.DB.prepare('SELECT * FROM generation_jobs WHERE id = ?').bind('legacy').first();
  assert.equal(old.reserved_micro, 800000);
});

test('word Mandarin equivalents and labeled Taiwanese/Jinjiang fallbacks survive assembly', () => {
  for (const dialect of ['Taiwanese Hokkien', 'Jinjiang Hokkien']) {
    const raw = sample();
    raw.parts[0].tokens[0].mandarin = { text: '朋友', pinyin: 'péngyǒu' };
    raw.parts[0].tokens[0].hokkien = { text: '朋友', romanization: 'pêng-iú', dialect };
    raw.parts[0].hokkien.dialect = dialect;
    const lesson = assemble(raw, preferences(), 'test');
    const span = lesson.units.find(u => u.kind === 'sentence').spans[0];
    assert.equal(span.mandarin.text, '朋友');
    assert.equal(span.hokkien.dialect, dialect);
    assert.match(span.hokkien.notes, /not verified Philippine Hokkien/);
    assert.equal(span.hokkien.status, 'draft');
    assert.deepEqual(span.hokkien.sources, []);
  }
});
test('five dollar cap keeps old reservations and stops calls at the cumulative ceiling', async t => {
  const { call, env, calls } = setup(t); env.TOTAL_BUDGET_USD = '5'; env.MAX_JOB_USD = '0.19';
  await env.DB.prepare("INSERT INTO generation_jobs (id,request_hash,request_json,status,reserved_micro,created_at,message) VALUES (?,?,?,?,?,?,?)")
    .bind('old', 'test', '{}', 'failed', 4900000, new Date().toISOString(), 'Retained').run();
  const result = await call('/api/lessons', preferences());
  assert.equal(result.code, 429); assert.equal(calls.length, 0);
  assert.match((await call('/api/status')).body.message, /\$0.10/);
});

const characterRequest = () => ({ requestID: '22222222-2222-4222-8222-222222222222', character: '六', jyutping: 'luk6', prefix: '佢', suffix: '點先收工。', word: '六點', wordEnglish: "six o'clock", occurrenceID: 'test-unit#1' });
test('character lookup shares budget, is idempotent, validates context and caches result', async t => {
  const { call, calls, env } = setup(t, (_, options) => options.method === 'POST'
    ? Response.json({ id: 'resp_character', status: 'queued' })
    : Response.json({ status: 'completed', output: [{ type: 'message', content: [{ type: 'output_text', text: JSON.stringify({ character: '六', english: 'six', explanation: "The numeral in six o'clock.", mandarin: { text: '六', pinyin: 'liù' } }) }] }], usage: { input_tokens: 500, output_tokens: 200 } }));
  env.TOTAL_BUDGET_USD = '5'; env.MAX_JOB_USD = '0.19';
  const request = characterRequest();
  const first = await call('/api/lookups', request);
  assert.equal(first.code, 200); assert.ok(first.body.reservedUSD <= 0.04);
  await call('/api/lookups', request); assert.equal(calls.length, 1);
  assert.equal((await call('/api/lookups', { ...request, occurrenceID: 'test-unit#2' })).code, 409);
  const paidBody = JSON.parse(calls[0].options.body);
  assert.equal(paidBody.max_output_tokens, 1500);
  assert.match(paidBody.input[0].content, /bound part of a word/);
  const complete = await call('/api/lessons/' + request.requestID);
  assert.equal(complete.body.lookup.english, 'six'); assert.equal(complete.body.lookup.mandarin.text, '六');
  assert.equal(complete.body.lesson, undefined);
  await call('/api/lessons/' + request.requestID); await call('/api/lookups', request);
  assert.equal(calls.length, 2, 'reopening must never generate again');
});
test('invalid character and oversized context are rejected before paid calls', async t => {
  const { call, calls } = setup(t);
  for (const patch of [{ character: '六點' }, { character: '👩🏽‍💻' }, { prefix: '字'.repeat(901) }, { jyutping: 'liu4 dian3' }]) {
    assert.equal((await call('/api/lookups', { ...characterRequest(), ...patch })).code, 400);
  }
  assert.equal(calls.length, 0);
});
test('character lookup cannot bypass the total ledger and never accepts a different character', async t => {
  const { call, calls, env } = setup(t, (_, options) => options.method === 'POST'
    ? Response.json({ id: 'resp_character', status: 'queued' })
    : Response.json({ status: 'completed', output: [{ type: 'message', content: [{ type: 'output_text', text: JSON.stringify({ character: '七', english: 'seven', explanation: 'Wrong occurrence', mandarin: null }) }] }] }));
  env.TOTAL_BUDGET_USD = '0.001';
  assert.equal((await call('/api/lookups', characterRequest())).code, 429); assert.equal(calls.length, 0);
  env.TOTAL_BUDGET_USD = '5';
  await call('/api/lookups', characterRequest());
  const failed = await call('/api/lessons/' + characterRequest().requestID);
  assert.equal(failed.body.status, 'failed'); assert.equal(failed.body.lookup, null);
});
