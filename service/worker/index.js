import { assemble, instruction, schema, validateRequest } from './lesson.js';
import { assembleLookup, lookupInstruction, lookupSchema, validateLookup } from './lookup.js';

const MAX_INPUT_BYTES = 26_000;
const MAX_OUTPUT_TOKENS = 12_000;
const json = (value, status = 200) => new Response(JSON.stringify(value), { status, headers: {
  'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' } });
const error = (message, status = 400) => json({ status: 'failed', message }, status);
async function hash(text) { return [...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)))].map(x => x.toString(16).padStart(2, '0')).join(''); }
async function authorized(request, env) {
  if (typeof env.APP_ACCESS_TOKEN !== 'string' || env.APP_ACCESS_TOKEN.length < 32) return false;
  const actual = request.headers.get('Authorization') ?? '';
  if (actual.length > 4200) return false;
  const a = await hash(actual), b = await hash(`Bearer ${env.APP_ACCESS_TOKEN}`);
  let difference = 0; for (let i = 0; i < a.length; i++) difference |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return difference === 0;
}
function config(env) {
  const inputPrice = Number(env.INPUT_USD_PER_MILLION), outputPrice = Number(env.OUTPUT_USD_PER_MILLION);
  const budget = Number(env.TOTAL_BUDGET_USD), maxJob = Number(env.MAX_JOB_USD);
  if (!env.MODEL_ID || !env.OPENAI_API_KEY || !env.DB || ![inputPrice, outputPrice, budget, maxJob].every(v => Number.isFinite(v) && v > 0) ||
      maxJob < ((MAX_INPUT_BYTES + 1024) * inputPrice * 1.25 + MAX_OUTPUT_TOKENS * outputPrice) / 1e6) throw Error('Service configuration is incomplete.');
  return { model: env.MODEL_ID, inputPrice, outputPrice, budgetMicro: Math.floor(budget * 1e6), reserveMicro: Math.ceil(maxJob * 1e6) };
}
async function bodyJSON(request, maximum = 4096) {
  if (!request.headers.get('Content-Type')?.includes('application/json')) throw Error('JSON request required.');
  const reader = request.body?.getReader(); if (!reader) throw Error('Missing request body.');
  const chunks = []; let size = 0;
  try { for (;;) { const { done, value } = await reader.read(); if (done) break; size += value.length; if (size > maximum) throw Error('Request is too large.'); chunks.push(value); } }
  finally { await reader.cancel().catch(() => {}); }
  const bytes = new Uint8Array(size); let offset = 0; for (const c of chunks) { bytes.set(c, offset); offset += c.length; }
  return JSON.parse(new TextDecoder().decode(bytes));
}
async function provider(env, path, options = {}) {
  const send = env.providerFetch ?? ((url, options) => fetch(url, options));
  const response = await send(`https://api.openai.com/v1/responses${path}`, {
    ...options, redirect: 'manual', signal: AbortSignal.timeout(45_000),
    headers: { Authorization: `Bearer ${env.OPENAI_API_KEY}`, 'Content-Type': 'application/json' }
  });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    const code = /^[a-z0-9_-]{1,80}$/i.test(body.error?.code ?? '') ? body.error.code : 'unspecified';
    const parameter = /^[a-z0-9_.\[\]-]{1,120}$/i.test(body.error?.param ?? '') ? body.error.param : 'unspecified';
    const failure = Error(`Provider rejected the request: HTTP ${response.status}, code ${code}, parameter ${parameter}.`);
    failure.providerStatus = response.status;
    throw failure;
  }
  const text = await response.text();
  if (text.length > 3_000_000) throw Error('Provider response exceeded the size limit.');
  return JSON.parse(text);
}
async function job(env, id) { return env.DB.prepare('SELECT * FROM generation_jobs WHERE id = ?').bind(id).first(); }
function publicJob(row) {
  const kind = JSON.parse(row.request_json).kind;
  return json({ status: row.status, [kind === 'character' ? 'lookup' : 'lesson']: row.result_json ? JSON.parse(row.result_json) : null,
    message: row.message, reservedUSD: row.reserved_micro / 1e6 });
}
function failureDescription(response) {
  const code = response.error?.code ?? response.incomplete_details?.reason;
  const safeCode = /^[a-z0-9_-]{1,100}$/i.test(code ?? '') ? code : 'unspecified';
  if (['insufficient_quota', 'credit_balance_exhausted', 'billing_hard_limit_reached', 'billing_not_active'].includes(safeCode)) {
    return `OpenAI API billing or quota prevented generation (${safeCode}). Check organization billing, limits and any linked promotional credits. No automatic paid retry was made.`;
  }
  return `Generation did not complete (${safeCode}). No automatic paid retry was made.`;
}
async function start(request, env, settings, isLookup = false) {
  let preferences;
  try { preferences = (isLookup ? validateLookup : validateRequest)(await bodyJSON(request, isLookup ? 8000 : 4096)); } catch { return error('Invalid or oversized request.'); }
  const requestJSON = JSON.stringify(preferences), requestHash = await hash(requestJSON);
  const existing = await job(env, preferences.requestID);
  if (existing) return existing.request_hash === requestHash ? publicJob(existing) : error('This request ID belongs to different preferences.', 409);
  const body = JSON.stringify({ model: settings.model, background: true, store: false, service_tier: 'default',
    reasoning: { effort: 'low' }, max_output_tokens: isLookup ? 1500 : MAX_OUTPUT_TOKENS,
    input: [{ role: 'system', content: isLookup ? lookupInstruction : instruction(preferences) }, { role: 'user', content: requestJSON }],
    text: { format: { type: 'json_schema', name: isLookup ? 'character_lookup' : 'cantonese_lesson', strict: true, schema: isLookup ? lookupSchema : schema(preferences.mode) } } });
  const inputBytes = new TextEncoder().encode(body).length;
  if (inputBytes > (isLookup ? 8000 : MAX_INPUT_BYTES)) return error('Generation input exceeds the budgeted size limit.');
  // UTF-8 bytes conservatively bound input tokens; include 1024 extra tokens for
  // protocol/schema overhead and cache-write uplift. Reserve the full output cap.
  const plannedReserve = Math.ceil((inputBytes + 1024) * settings.inputPrice * 1.25 + (isLookup ? 1500 : MAX_OUTPUT_TOKENS) * settings.outputPrice);
  if (plannedReserve > Math.min(settings.reserveMicro, isLookup ? 40000 : settings.reserveMicro)) return error('This request exceeds the spending limit.', 429);
  // One atomic SQLite statement reserves budget and idempotency before a paid request.
  const reservation = await env.DB.prepare(`INSERT OR IGNORE INTO generation_jobs
    (id, request_hash, request_json, status, reserved_micro, created_at, message)
    SELECT ?, ?, ?, 'starting', ?, ?, 'Starting generation.'
    WHERE (SELECT COALESCE(SUM(reserved_micro), 0) FROM generation_jobs) + ? <= ?
      AND (SELECT COUNT(*) FROM generation_jobs WHERE status IN ('starting', 'queued', 'in_progress')) = 0`)
    .bind(preferences.requestID, requestHash, requestJSON, plannedReserve, new Date().toISOString(), plannedReserve, settings.budgetMicro).run();
  if (!reservation.meta.changes) {
    const raced = await job(env, preferences.requestID);
    if (raced) return raced.request_hash === requestHash ? publicJob(raced) : error('Conflicting request ID.', 409);
    return error('The service budget is reserved or another generation is running. Resume the existing request or check the service budget.', 429);
  }
  try {
    const response = await provider(env, '', { method: 'POST', body });
    if (!/^resp_[A-Za-z0-9_-]+$/.test(response.id ?? '')) throw Error('Provider did not return a valid request ID.');
    await env.DB.prepare("UPDATE generation_jobs SET response_id = ?, status = 'queued', message = ? WHERE id = ?")
      .bind(response.id, isLookup ? 'Looking up the selected character in context.' : 'Generating the complete lesson.', preferences.requestID).run();
  } catch (failure) {
    console.error(JSON.stringify({ event: 'generation_start_failure', kind: failure.name,
      phase: failure.providerStatus ? 'provider_http' : failure.message === 'Provider did not return a valid request ID.' ? 'response_id' : 'transport_or_storage',
      status: failure.providerStatus ?? null, stack: String(failure.stack ?? '').split('\n').slice(1, 4) }));
    // Ambiguous failures keep their reservation; never retry POST automatically.
    await env.DB.prepare("UPDATE generation_jobs SET status = 'failed', message = ? WHERE id = ?")
      .bind(`${failure.providerStatus ? failure.message : 'Generation could not be started or confirmed.'} No automatic retry was made. The reserved budget is retained until reviewed.`, preferences.requestID).run();
  }
  return publicJob(await job(env, preferences.requestID));
}
async function check(env, id, settings, cancel = false) {
  const row = await job(env, id);
  if (!row) return error('Request not found. Existing lessons are unchanged.', 404);
  if (['completed', 'failed', 'cancelled'].includes(row.status)) {
    // Older failed jobs may lack a useful provider error. Retrieve diagnostics only;
    // never restart generation or release an ambiguous spending reservation.
    if (row.status === 'failed' && row.response_id && !row.usage_json && row.message === 'Generation did not complete. No automatic paid retry was made.') {
      try {
        const diagnostic = await provider(env, `/${row.response_id}`);
        if (['failed', 'incomplete'].includes(diagnostic.status)) {
          const message = failureDescription(diagnostic);
          await env.DB.prepare('UPDATE generation_jobs SET message = ? WHERE id = ? AND status = ?').bind(message, id, 'failed').run();
          return publicJob(await job(env, id));
        }
      } catch { /* The saved failure and reservation remain intact. */ }
    }
    return publicJob(row);
  }
  if (!row.response_id) {
    if (Date.now() - Date.parse(row.created_at) > 120_000) {
      await env.DB.prepare("UPDATE generation_jobs SET status = 'failed', message = ? WHERE id = ? AND response_id IS NULL")
        .bind('The start could not be confirmed. Budget remains reserved; do not repeatedly retry generation.', id).run();
      return publicJob(await job(env, id));
    }
    return publicJob(row);
  }
  let response;
  try { response = await provider(env, `/${row.response_id}${cancel ? '/cancel' : ''}`, cancel ? { method: 'POST' } : {}); }
  catch { return error('Could not check the existing generation. Resume this request later; no new generation was started.', 503); }
  let status = response.status, lesson = null, message = 'Generating the complete lesson.';
  if (status === 'completed') {
    try {
      const contents = (response.output ?? []).filter(o => o.type === 'message').flatMap(o => o.content ?? []);
      if (contents.some(c => c.type === 'refusal')) throw Error('Provider refusal.');
      const output = contents.filter(c => c.type === 'output_text').map(c => c.text).join('');
      const preferences = JSON.parse(row.request_json);
      lesson = preferences.kind === 'character' ? assembleLookup(JSON.parse(output), preferences) : assemble(JSON.parse(output), preferences, settings.model, row.created_at);
      message = preferences.kind === 'character' ? 'Character meaning ready. Language references remain drafts.' : 'Lesson ready. Language references remain drafts.';
    } catch { status = 'failed'; message = 'The generated lesson failed structural or language-format checks. Nothing was added to your library. A new attempt requires your action.'; }
  } else if (['incomplete', 'failed', 'cancelled'].includes(status)) {
    status = status === 'cancelled' ? 'cancelled' : 'failed';
    message = status === 'cancelled' ? 'Generation cancelled. Work already performed may be billed.' : failureDescription(response);
  } else if (!['queued', 'in_progress'].includes(status)) { status = 'failed'; message = 'Unexpected provider state. No new generation was started.'; }
  const usage = response.usage;
  const terminal = ['completed', 'failed', 'cancelled'].includes(status);
  const canReconcile = terminal && Number.isSafeInteger(usage?.input_tokens) && usage.input_tokens >= 0 && Number.isSafeInteger(usage?.output_tokens) && usage.output_tokens >= 0;
  // Conservative estimate includes cache-write pricing; this is not an invoice.
  const cost = canReconcile ? Math.ceil(usage.input_tokens * settings.inputPrice * 1.25 + usage.output_tokens * settings.outputPrice) : row.reserved_micro;
  await env.DB.prepare(`UPDATE generation_jobs SET status = ?, result_json = ?, message = ?, reserved_micro = ?, usage_json = ?
    WHERE id = ? AND status NOT IN ('completed', 'failed', 'cancelled')`)
    .bind(status, lesson ? JSON.stringify(lesson) : null, message, cost, canReconcile ? JSON.stringify(usage) : null, id).run();
  return publicJob(await job(env, id));
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const user = request.headers.get('oai-authenticated-user-id');
    if (url.pathname === '/' && request.method === 'GET' && user) {
      return new Response(`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>CantoLearning private service</title><style>body{font:18px system-ui;max-width:680px;margin:64px auto;padding:24px;line-height:1.6}a{color:#0759b5}</style><h1>CantoLearning</h1><p>Private lesson service for your native iPad app.</p><p>Download the connection file on your iPad, then open CantoLearning → Settings → Lesson service → Import connection file.</p><p><a href="/connection.json">Download private iPad connection</a></p><p>Keep the connection file private. It grants access to your generation budget. Lessons already saved on your iPad work offline.</p><p>Hokkien output is experimental and labeled by dialect and spelling system. No audio is generated.</p></html>`, { headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store', 'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'self'", 'Referrer-Policy': 'no-referrer' } });
    }
    if (url.pathname === '/connection.json' && request.method === 'GET' && user) {
      if (!env.SITE_ACCESS_TOKEN || !env.APP_ACCESS_TOKEN) return error('Connection provisioning is not complete.', 503);
      return new Response(JSON.stringify({ version: 1, url: url.origin, siteToken: env.SITE_ACCESS_TOKEN, appToken: env.APP_ACCESS_TOKEN }),
        { headers: { 'Content-Type': 'application/json', 'Content-Disposition': 'attachment; filename="CantoLearning-connection.json"', 'Cache-Control': 'private, no-store', 'X-Content-Type-Options': 'nosniff' } });
    }
    if (!await authorized(request, env)) return error('Private service access is required.', 401);
    let settings;
    try { settings = config(env); } catch { return error('The lesson service has not been fully configured.', 503); }
    try {
      if (url.pathname === '/api/provider-check' && request.method === 'GET') {
        try {
          let legacyRedirectSupported = true;
          try { new Request('https://api.openai.com/', { redirect: 'error' }); } catch { legacyRedirectSupported = false; }
          const send = env.providerFetch ?? ((url, options) => fetch(url, options));
          const r = await send(`https://api.openai.com/v1/models/${encodeURIComponent(settings.model)}`, {
            headers: { Authorization: `Bearer ${env.OPENAI_API_KEY}` }, redirect: 'manual', signal: AbortSignal.timeout(15_000) });
          const result = await r.json();
          return json({ status: r.ok ? 'ready' : 'failed', http: r.status, model: r.ok ? result.id : null, legacyRedirectSupported,
            code: /^[a-z0-9_-]{1,80}$/i.test(result.error?.code ?? '') ? result.error.code : null });
        } catch (failure) {
          console.error(JSON.stringify({ event: 'provider_check_failure', kind: failure.name, stack: String(failure.stack ?? '').split('\n').slice(1, 4) }));
          const diagnostic = String(failure.message).replaceAll(env.OPENAI_API_KEY, '[redacted]').slice(0, 240);
          return error(`Provider connectivity check failed (${failure.name}): ${diagnostic}`, 503);
        }
      }
      if (url.pathname === '/api/status' && request.method === 'GET') {
        const total = await env.DB.prepare('SELECT COALESCE(SUM(reserved_micro), 0) AS total FROM generation_jobs').first();
        return json({ status: 'ready', reservedUSD: settings.reserveMicro / 1e6,
          message: `Connected. Remaining conservative budget: $${Math.max(0, (settings.budgetMicro - total.total) / 1e6).toFixed(2)}. A lesson reserves up to $${(settings.reserveMicro / 1e6).toFixed(2)}. Saved lessons need no further API calls.` });
      }
      if (url.pathname === '/api/lessons' && request.method === 'POST') return await start(request, env, settings);
      if (url.pathname === '/api/lookups' && request.method === 'POST') return await start(request, env, settings, true);
      const match = url.pathname.match(/^\/api\/lessons\/([0-9a-f-]{36})(\/cancel)?$/i);
      if (match && ((request.method === 'GET' && !match[2]) || (request.method === 'POST' && match[2]))) return await check(env, match[1], settings, !!match[2]);
      return error('Endpoint not found.', 404);
    } catch { return error('The service could not complete this operation. Existing lessons and request records are retained.', 503); }
  }
};
