// 스프린트 3C 재검수 — 안드로이드의 「느린 응답」·「세션 끊기」를 만드는 중계기 (평가자 작성, 확인이 끝나면 지운다).
// 방법과 지킬 것: harness/reviews/emulator-session-plan.md 2장.
//
//   node harness/checks/sprint-3C-android-proxy.mjs --serve [--port 8790] [--minutes 240] [--log <파일>]
//
// --serve 가 없으면 아무것도 열지 않고 SKIP 으로 끝난다 (run-all.sh 가 sprint-* 를 모두 실행하므로).
// 127.0.0.1 에만 연다. 보내는 곳은 guard.sh 가 확인한 검사용 프로젝트 하나로 고정이고, 요청의 Host·절대 주소·CONNECT 는 따르지 않는다.
// 로그: 시각, 메서드, 경로(질의 뺌, ID·파일 이름 가림), 상태 코드, 길이, 걸린 시간, 무엇을 했는지. 토큰·키·본문은 적지 않는다.
//
// 조작은 <포트+1> 로 한다 (켤 때는 통과만):
//   curl -s -X POST 'http://127.0.0.1:8791/set?slow=8000&count=1&only=patch'   서버에 반영된 뒤 응답만 8초 늦춤
//        only: patch(할 일 PATCH) · rpc(rest/v1/rpc 전부) · rpc:<이름> · both(기본). count 를 빼면 slow=0 까지 계속
//   curl -s -X POST 'http://127.0.0.1:8791/set?exp=120'      다음 로그인·갱신부터 앱이 받는 토큰의 exp 를 120초 뒤로 (0 = 그대로)
//   curl -s -X POST 'http://127.0.0.1:8791/set?refuse=1'     갱신 거절. 응답은 지어내지 않는다: refresh_token 만 없는 값으로 바꿔 서버의 거절을 그대로 준다
//   curl -s -X POST 'http://127.0.0.1:8791/set?down=drop'    연결을 끊음. down=503 은 503. down= 은 끔. (대조용: 세션이 끝나면 안 된다)
//   curl -s -X POST 'http://127.0.0.1:8791/set?reset=1'      모두 끄고 통과만
//   curl -s 'http://127.0.0.1:8791/state'
import http from 'node:http';
import https from 'node:https';
import tls from 'node:tls';
import { appendFileSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const argv = process.argv.slice(2);
if (!argv.includes('--serve')) {
  console.log('SKIP 중계기 — --serve 일 때만 연다 (판정 없음)');
  process.exit(0);
}
const opt = (name, fallback) => { const i = argv.indexOf(`--${name}`); return i < 0 ? fallback : argv[i + 1]; };
const HERE = dirname(fileURLToPath(import.meta.url));
try {
  execFileSync('bash', [join(HERE, 'guard.sh')], { stdio: ['ignore', 'ignore', 'inherit'] });
} catch {
  console.log('FAIL guard.sh 가 중단시킴 — 중계기를 열지 않음');
  process.exit(1);
}
// guard 가 방금 검사용이라고 확인한 바로 그 파일에서 읽는다 (환경 변수는 보지 않는다).
const target = new URL(execFileSync('bash', ['-c', '. "$1"; env_value "$2" SUPABASE_URL', '_', join(HERE, 'env.sh'), join(HERE, '../../app/.env.test')], { encoding: 'utf8' }));
if (target.protocol !== 'https:') { console.log('FAIL 검사용 주소가 https 가 아님'); process.exit(1); }
const HOST = target.hostname;
const PORT = Number(opt('port', '8790'));
const LOG = opt('log', join(HERE, 'artifacts', 'sprint-3C-relay.log'));

const fresh = () => ({ slow: 0, count: Infinity, only: 'both', exp: 0, refuse: false, down: '' });
let S = fresh();
const real = new Map(); // 앱에 준 토큰 → 서버의 토큰. 메모리에만 둔다
const tally = { requests: 0, slowed: 0, swapped: 0, rewritten: 0, refused: 0, ws: 0 };

const mask = (url) => url.split('?')[0]
  .replace(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi, '<id>')
  .replace(/^(\/storage\/v1\/object\/(?:sign\/|public\/|authenticated\/)?[^/]+)\/.*$/, '$1/<파일>')
  .replace(/^(\/auth\/v1\/[a-z_]+)\/.*$/, '$1/<가림>')
  .slice(0, 80);
const log = (line) => { appendFileSync(LOG, `${new Date().toISOString().slice(11, 23)} ${line}\n`); };
const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');

// 앱이 보낸 Authorization 을 서버의 것으로 되돌린다.
function restore(headers) {
  const m = /^Bearer (.+)$/i.exec(headers.authorization ?? '');
  const token = m && real.get(m[1]);
  if (!token) return false;
  headers.authorization = `Bearer ${token}`;
  tally.swapped++;
  return true;
}
// 토큰이 든 응답의 exp 를 앞당긴다. 서명은 맞지 않게 되지만 앱은 서명을 보지 않고, 서버에는 원래 토큰이 간다.
function shorten(body) {
  let json;
  try { json = JSON.parse(body.toString('utf8')); } catch { return null; }
  const s = json?.access_token ? json : json?.session?.access_token ? json.session : null;
  if (!s) return null;
  const [head, payload, sign] = s.access_token.split('.');
  const claims = JSON.parse(Buffer.from(payload, 'base64url').toString('utf8'));
  claims.exp = Math.floor(Date.now() / 1000) + S.exp;
  const fake = `${head}.${b64(claims)}.${sign}`;
  real.set(fake, s.access_token);
  s.access_token = fake;
  if ('expires_in' in s) s.expires_in = S.exp;
  if ('expires_at' in s) s.expires_at = claims.exp;
  tally.rewritten++;
  return Buffer.from(JSON.stringify(json));
}
function shouldSlow(method, path) {
  if (!(S.slow > 0) || !(S.count > 0)) return false;
  const patch = method === 'PATCH' && path === '/rest/v1/tasks';
  const rpc = method === 'POST' && path.startsWith('/rest/v1/rpc/');
  const hit = S.only === 'patch' ? patch : S.only === 'rpc' ? rpc : S.only.startsWith('rpc:') ? rpc && path.endsWith(`/${S.only.slice(4)}`) : patch || rpc;
  if (hit) { S.count--; tally.slowed++; }
  return hit;
}
const localPath = (url) => url.startsWith('/') && !url.startsWith('//');

const server = http.createServer((req, res) => {
  const t0 = Date.now();
  const chunks = [];
  req.on('data', (c) => chunks.push(c));
  req.on('error', () => {});
  req.on('end', () => {
    tally.requests++;
    let body = Buffer.concat(chunks);
    const notes = [];
    const done = (status, length) => log(`${req.method} ${mask(req.url)} ${status} 보냄 ${Buffer.concat(chunks).length} 받음 ${length} ${Date.now() - t0}ms${notes.length ? ` [${notes.join(', ')}]` : ''}`);
    if (!localPath(req.url)) { res.writeHead(400).end(); done(400, 0); return; }
    if (S.down === 'drop') { notes.push('끊음'); done('-', 0); req.socket.destroy(); return; }
    if (S.down === '503') { notes.push('503'); res.writeHead(503, { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'content-type': 'text/plain' }).end('unavailable'); done(503, 11); return; }
    const path = req.url.split('?')[0];
    const query = new URLSearchParams(req.url.split('?')[1] ?? '');
    const headers = { ...req.headers, host: HOST, 'accept-encoding': 'identity' };
    delete headers.connection;
    delete headers['transfer-encoding'];
    if (restore(headers)) notes.push('토큰 되돌림');
    if (S.refuse && req.method === 'POST' && path === '/auth/v1/token' && query.get('grant_type') === 'refresh_token') {
      body = Buffer.from(JSON.stringify({ refresh_token: randomBytes(9).toString('hex') }));
      tally.refused++;
      notes.push('갱신 거절');
    }
    if (body.length || !['GET', 'HEAD', 'OPTIONS'].includes(req.method)) headers['content-length'] = String(body.length);
    const slow = shouldSlow(req.method, path);
    const up = https.request({ host: HOST, port: 443, servername: HOST, method: req.method, path: req.url, headers }, (r) => {
      const parts = [];
      r.on('data', (c) => parts.push(c));
      r.on('error', () => { notes.push('서버 응답 끊김'); done('-', 0); res.destroy(); });
      r.on('end', async () => {
        let out = Buffer.concat(parts);
        const h = { ...r.headers };
        delete h['transfer-encoding'];
        delete h.connection;
        if (S.exp > 0 && r.statusCode === 200 && /^\/auth\/v1\/(token|signup|verify)$/.test(path)) {
          const changed = shorten(out);
          if (changed) { out = changed; notes.push(`exp ${S.exp}초`); }
        }
        if (req.method !== 'HEAD' && r.statusCode !== 204 && r.statusCode !== 304) h['content-length'] = String(out.length);
        if (slow) { // 여기서는 서버에 이미 반영됐다
          notes.push(`응답 늦춤 ${S.slow}ms`);
          log(`${req.method} ${mask(req.url)} ${r.statusCode} 서버 응답 받음, 붙잡는 중`);
          await new Promise((ok) => setTimeout(ok, S.slow));
        }
        done(r.statusCode, out.length);
        if (!res.destroyed) res.writeHead(r.statusCode, h).end(out);
      });
    });
    up.on('error', () => { notes.push('서버 연결 실패'); done('-', 0); req.socket.destroy(); });
    up.end(body);
  });
});

// 실시간 신호 (websocket): 그대로 이어 준다. 질의에 키가 있으므로 경로만 적는다.
server.on('upgrade', (req, socket, head) => {
  socket.on('error', () => {});
  if (S.down || !localPath(req.url)) { log(`WS ${mask(req.url)} - [끊음]`); socket.destroy(); return; }
  tally.ws++;
  const up = tls.connect({ host: HOST, port: 443, servername: HOST, ALPNProtocols: ['http/1.1'] }, () => {
    const headers = { ...req.headers, host: HOST };
    restore(headers);
    up.write(`GET ${req.url} HTTP/1.1\r\n${Object.entries(headers).map(([k, v]) => `${k}: ${v}`).join('\r\n')}\r\n\r\n`);
    if (head.length) up.write(head);
    up.pipe(socket);
    socket.pipe(up);
  });
  let status = '-';
  up.once('data', (d) => { status = /^HTTP\/1\.1 (\d+)/.exec(d.subarray(0, 20).toString('latin1'))?.[1] ?? '-'; log(`WS ${mask(req.url)} ${status} 열림`); });
  up.on('error', () => socket.destroy());
  up.on('close', () => { log(`WS ${mask(req.url)} 닫힘 받음 ${up.bytesRead} 보냄 ${up.bytesWritten}`); socket.destroy(); });
  socket.on('close', () => up.destroy());
  live.add(socket);
  socket.on('close', () => live.delete(socket));
});
const live = new Set();
server.on('connect', (_, socket) => { log('CONNECT 거절'); socket.destroy(); });
server.on('clientError', (_, socket) => socket.destroy());

const view = () => JSON.stringify({ ...S, count: S.count === Infinity ? '계속' : S.count, 셈: tally });
const control = http.createServer((req, res) => {
  const [path, q] = req.url.split('?');
  // 브라우저의 다른 페이지가 조작하지 못하게 한다.
  if (req.headers.origin || !/^(127\.0\.0\.1|localhost):\d+$/.test(req.headers.host ?? '')) { res.writeHead(403).end(); return; }
  if (path === '/set' && req.method === 'POST') {
    const p = new URLSearchParams(q ?? '');
    if (p.has('reset')) S = fresh();
    if (p.has('slow')) { S.slow = Number(p.get('slow')) || 0; S.count = p.has('count') ? Number(p.get('count')) : Infinity; S.only = p.get('only') ?? 'both'; }
    if (p.has('exp')) S.exp = Number(p.get('exp')) || 0;
    if (p.has('refuse')) S.refuse = p.get('refuse') === '1';
    if (p.has('down')) { S.down = ['drop', '503'].includes(p.get('down')) ? p.get('down') : ''; if (S.down) for (const s of live) s.destroy(); }
    log(`조작 ${view()}`);
  } else if (path !== '/state') { res.writeHead(404).end(); return; }
  res.writeHead(200, { 'content-type': 'application/json; charset=utf-8' }).end(`${view()}\n`);
});
const stop = () => { log('중계기 끔'); process.exit(0); };
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
setTimeout(stop, Number(opt('minutes', '240')) * 60000).unref();
for (const [s, port] of [[server, PORT], [control, PORT + 1]]) {
  s.on('error', (e) => { console.log(`FAIL 포트 ${port} 를 열지 못함: ${e.code}`); process.exit(1); });
  s.listen(port, '127.0.0.1');
}
log(`중계기 켬 127.0.0.1:${PORT}, 조작 ${PORT + 1}`);
console.log(`중계기 127.0.0.1:${PORT} → 검사용 프로젝트, 조작 127.0.0.1:${PORT + 1}, 로그 ${LOG}`);
