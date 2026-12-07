'use strict';

const http = require('node:http');
const https = require('node:https');

const PORT = Number(process.env.SERVER_PORT || 3748);
const DEEPSEEK_API_KEY = process.env.DEEPSEEK_API_KEY || 'sk-enrai-jfHMuZ3BWMA7RRmhHVmpKvjogxB89y4TsZjyCdaw';
const ACCESS_TOKEN = process.env.API_ACCESS_TOKEN || '';
const MAX_BODY_BYTES = 12 * 1024 * 1024;

if (!Number.isInteger(PORT) || PORT < 1 || PORT > 3748) {
  console.error('[GrokClone] FATAL: SERVER_PORT Pterodactyl tidak valid atau tidak tersedia. Server tidak akan memakai port fallback.');
  process.exit(1);
}
if (!DEEPSEEK_API_KEY) {
  console.error('[GrokClone] FATAL: DEEPSEEK_API_KEY belum diatur pada environment Pterodactyl.');
  process.exit(1);
}

function send(res, status, data) {
  const body = JSON.stringify(data);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Cache-Control': 'no-store',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  });
  res.end(body);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let size = 0;
    const chunks = [];
    req.on('data', chunk => {
      size += chunk.length;
      if (size > MAX_BODY_BYTES) {
        reject(Object.assign(new Error('Request terlalu besar (maksimal 12 MB).'), { status: 413 }));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try { resolve(JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}')); }
      catch { reject(Object.assign(new Error('JSON request tidak valid.'), { status: 400 })); }
    });
    req.on('error', reject);
  });
}

const server = http.createServer(async (req, res) => {
  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    });
    return res.end();
  }

  const url = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  if (req.method === 'GET' && url.pathname === '/health') {
    return send(res, 200, { ok: true, service: 'GrokClone API', port: PORT });
  }

  if (req.method !== 'POST' || url.pathname !== '/v1/chat/completions') {
    return send(res, 404, { error: { message: 'Endpoint tidak ditemukan.' } });
  }

  if (ACCESS_TOKEN) {
    const supplied = (req.headers.authorization || '').replace(/^Bearer\s+/i, '');
    if (supplied !== ACCESS_TOKEN) return send(res, 401, { error: { message: 'Access token tidak valid.' } });
  }

  let payload;
  try { payload = await readBody(req); }
  catch (e) { return send(res, e.status || 400, { error: { message: e.message } }); }

  if (!Array.isArray(payload.messages) || payload.messages.length === 0) {
    return send(res, 400, { error: { message: 'messages wajib berupa array dan tidak boleh kosong.' } });
  }

  const upstreamBody = JSON.stringify({
    model: typeof payload.model === 'string' ? payload.model : 'deepseek-chat',
    messages: payload.messages,
    stream: false,
    max_tokens: Number.isInteger(payload.max_tokens) ? Math.min(payload.max_tokens, 8192) : 4096,
  });

  const upstream = https.request('https://api.deepseek.com/chat/completions', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${DEEPSEEK_API_KEY}`,
      'Content-Length': Buffer.byteLength(upstreamBody),
    },
    timeout: 110000,
  }, upstreamRes => {
    let raw = '';
    upstreamRes.setEncoding('utf8');
    upstreamRes.on('data', chunk => { raw += chunk; });
    upstreamRes.on('end', () => {
      let parsed;
      try { parsed = JSON.parse(raw); }
      catch { return send(res, 502, { error: { message: 'Respons dari DeepSeek bukan JSON valid.' } }); }
      return send(res, upstreamRes.statusCode || 502, parsed);
    });
  });

  upstream.on('timeout', () => upstream.destroy(new Error('DeepSeek request timeout.')));
  upstream.on('error', err => send(res, 502, { error: { message: `DeepSeek upstream error: ${err.message}` } }));
  upstream.end(upstreamBody);
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`[GrokClone API] ONLINE 127.0.0.1:${PORT}`);
  console.log(`[GrokClone API] Port allocation Pterodactyl: ${PORT}`);
});
