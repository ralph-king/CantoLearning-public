// Explicit operator smoke test. `start MODE` creates ONE paid job; all other operations only observe.
// Connection credentials and generated test output stay in Git-ignored directories.
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
const base = new URL('../', import.meta.url);
const connection = JSON.parse(await readFile(new URL('private-data/CantoLearning-connection.json', base), 'utf8'));
const [operation = 'status', mode = 'paragraph'] = process.argv.slice(2);
if (!['status', 'provider-check', 'start', 'check'].includes(operation) || !['paragraph', 'dialogue'].includes(mode)) throw Error('Use status, provider-check, start MODE, or check MODE.');
const output = new URL('artifacts/live-tests/', base);
await mkdir(output, { recursive: true });
let path = `/api/${operation === 'provider-check' ? 'provider-check' : 'status'}`, body;
if (['start', 'check'].includes(operation)) {
  const file = new URL(`${mode}-request.json`, output);
  if (operation === 'start') {
    try { await readFile(file); throw Error('An existing request record prevents a second paid start. Use check.'); }
    catch (e) { if (e.code !== 'ENOENT') throw e; }
    body = { requestID: randomUUID(), mode, topic: mode === 'paragraph' ? 'Ordering breakfast with a friend in Hong Kong' : 'Planning a weekend walk with a friend',
      seed: mode === 'paragraph' ? '早餐' : '朋友', difficulty: 'Beginner', includeHokkien: true, reviewExpressions: ['一齊'] };
    await writeFile(file, JSON.stringify(body, null, 2), { flag: 'wx' }); path = '/api/lessons';
  } else { const request = JSON.parse(await readFile(file, 'utf8')); path = `/api/lessons/${request.requestID}`; }
}
try {
  const response = await fetch(connection.url + path, { method: body ? 'POST' : 'GET', redirect: 'error',
    headers: { 'OAI-Sites-Authorization': `Bearer ${connection.siteToken}`, Authorization: `Bearer ${connection.appToken}`, 'Content-Type': 'application/json' },
    ...(body ? { body: JSON.stringify(body) } : {}), signal: AbortSignal.timeout(50_000) });
  if (!response.headers.get('content-type')?.includes('application/json')) throw Error(`Non-JSON service response (${response.status}).`);
  const result = await response.json();
  await writeFile(new URL(`${operation === 'status' ? 'budget' : operation === 'provider-check' ? 'provider-check' : mode}-result.json`, output), JSON.stringify(result, null, 2));
  console.log(JSON.stringify({ http: response.status, status: result.status, message: result.message, providerHTTP: result.http, providerCode: result.code, reservedUSD: result.reservedUSD,
    ...(result.lesson ? { lessonID: result.lesson.id, units: result.lesson.units.length,
      hokkienUnits: result.lesson.units.filter(u => u.hokkien.status !== 'unavailable').length } : {}) }));
  if (!response.ok) process.exitCode = 1;
} catch(e) { console.error(JSON.stringify({ error: 'Service test failed. Existing request record retained; check before retrying.', code: e.cause?.code ?? e.name })); process.exitCode = 1; }
