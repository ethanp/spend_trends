// Runs the extension in Chrome for Testing against made-up Amazon pages and a
// made-up Finances server. Every host name is sent to this computer, so nothing
// here can reach Amazon. Skipped where Chrome for Testing is not installed.
import assert from 'node:assert/strict';
import { execFileSync, spawn } from 'node:child_process';
import { cpSync, existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import http from 'node:http';
import https from 'node:https';
import { homedir, tmpdir } from 'node:os';
import path from 'node:path';
import { test } from 'node:test';

const browsers = path.join(homedir(), 'Library/Caches/ms-playwright');
const chrome = (existsSync(browsers) ? readdirSync(browsers) : [])
  .map((folder) => path.join(browsers, folder, 'chrome-mac-arm64/Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing'))
  .find(existsSync);

const wholeFoodsOrder = (number, date, total) => `
  <div class="card"><span>ORDER PLACED</span><br><span>${date}</span><div>TOTAL</div><div>$${total}</div>
  <div>ORDER # <span>${number}</span></div>
  <a href="/uff/your-account/order-details?orderID=${number}&almBrandId=VUZHIFdob2xlIEZvb2Rz">View order details</a></div>`;
const otherOrder = (number, date, total, product) => `
  <div class="card"><div>Order placed</div><div>${date}</div><div>Total</div><div>$${total}</div>
  <div>Order # <bdi>${number}</bdi></div><a href="/dp/B000">${product}</a></div>`;
const allOrders = [
  wholeFoodsOrder('112-0000001-0000001', 'December 21, 2026', '95.11'),
  otherOrder('112-0000002-0000002', 'December 14, 2026', '8.99', '365 by Whole Foods Market, Dried Mango'),
  ...Array.from({ length: 11 }, (_, index) =>
    otherOrder(`113-0000000-00000${10 + index}`, 'December 2, 2026', '20.00', 'USB cable')),
];
const ordersPage = (startIndex) => `<!DOCTYPE html><body><header id="navbar">Orders 147-1111111-2222222</header>
  <div id="list"></div><script>setTimeout(() => {
    document.getElementById('list').innerHTML = ${JSON.stringify(
      `<label><span>${allOrders.length} orders</span> placed in</label><div>${allOrders.slice(startIndex, startIndex + 10).join('')}</div>`)};
  }, 700)</script></body>`;

test('reads made-up orders in a hidden tab and saves the Whole Foods ones', { skip: !chrome, timeout: 50_000 }, async (t) => {
  const folder = mkdtempSync(path.join(tmpdir(), 'amazon_order_reader-'));
  t.after(() => rmSync(folder, { recursive: true, force: true, maxRetries: 10, retryDelay: 200 }));
  execFileSync('openssl', ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '2', '-subj', '/CN=www.amazon.com',
    '-keyout', path.join(folder, 'key.pem'), '-out', path.join(folder, 'certificate.pem')], { stdio: 'ignore' });

  let isSignedOut = false;
  let isRobotChecked = false;
  let listLoads = 0;
  const amazon = https.createServer({
    key: readFileSync(path.join(folder, 'key.pem')), cert: readFileSync(path.join(folder, 'certificate.pem')),
  }, (request, response) => {
    const url = new URL(request.url, 'https://www.amazon.com');
    response.setHeader('Content-Type', 'text/html; charset=utf-8');
    if (url.pathname === '/your-orders/orders') listLoads++;
    if (isRobotChecked) response.end('<body><p>Click the button below to continue shopping</p><button>Continue shopping</button></body>');
    else if (isSignedOut && url.pathname === '/your-orders/orders') response.writeHead(302, { Location: '/ap/signin' }).end();
    else response.end(url.pathname === '/your-orders/orders' ? ordersPage(Number(url.searchParams.get('startIndex'))) : 'Sign in');
  });
  const saved = [];
  // No CORS headers, like the real one: the extension must be allowed through.
  const finances = http.createServer(async (request, response) => {
    let body = '';
    for await (const chunk of request) body += chunk;
    saved.push({ method: request.method, url: request.url, rows: JSON.parse(body || 'null') });
    response.writeHead(201).end();
  });
  for (const server of [amazon, finances]) {
    await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
    t.after(() => { server.closeAllConnections(); server.close(); });
  }

  const extension = path.join(folder, 'extension');
  cpSync(path.join(import.meta.dirname, '..'), extension, { recursive: true });
  // Stands in for the person allowing the address in Chrome's own dialog.
  const manifest = JSON.parse(readFileSync(path.join(extension, 'manifest.json')));
  manifest.host_permissions.push('http://home-server.test/*');
  writeFileSync(path.join(extension, 'manifest.json'), JSON.stringify(manifest));

  const browser = spawn(chrome, [
    '--headless=new', `--user-data-dir=${path.join(folder, 'profile')}`, '--remote-debugging-port=0', '--no-first-run',
    `--load-extension=${extension}`, `--disable-extensions-except=${extension}`, '--ignore-certificate-errors',
    `--host-resolver-rules=MAP www.amazon.com:443 127.0.0.1:${amazon.address().port}, MAP home-server.test 127.0.0.1, MAP * ~NOTFOUND, EXCLUDE 127.0.0.1`,
    'about:blank',
  ], { stdio: ['ignore', 'ignore', 'pipe'] });
  t.after(() => browser.kill('SIGKILL'));
  const devTools = await new Promise((resolve) => {
    let errors = '';
    browser.stderr.on('data', (chunk) => {
      errors += chunk;
      const address = errors.match(/ws:\/\/\S+/)?.[0];
      if (address) resolve(new WebSocket(address));
    });
  });
  t.after(() => devTools.close());
  await new Promise((resolve) => devTools.addEventListener('open', resolve));
  const waiting = new Map();
  let lastId = 0;
  devTools.addEventListener('message', ({ data }) => {
    const message = JSON.parse(data);
    waiting.get(message.id)?.(message);
  });
  const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
    const id = ++lastId;
    waiting.set(id, (message) => (message.error ? reject(new Error(message.error.message)) : resolve(message.result)));
    devTools.send(JSON.stringify({ id, method, params, sessionId }));
  });
  const until = async (check) => {
    for (;;) {
      const found = await check();
      if (found) return found;
      await new Promise((resolve) => setTimeout(resolve, 200));
    }
  };

  // The extension opens its settings page when installed.
  const settings = await until(async () => (await send('Target.getTargets')).targetInfos
    .find((target) => target.type === 'page' && target.url.endsWith('/settings.html')));
  const { sessionId } = await send('Target.attachToTarget', { targetId: settings.targetId, flatten: true });
  const evaluate = async (expression) => {
    const { result, exceptionDetails } = await send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }, sessionId);
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
    return result.value;
  };
  await until(() => evaluate(`document.readyState === 'complete'`));
  await evaluate(`chrome.storage.local.set({ serverAddress: 'http://home-server.test:${finances.address().port}' })`);
  await evaluate(`document.getElementById('readNow').click()`);
  const readAfter = (previousReadId) => until(() => evaluate(
    `chrome.storage.local.get().then((kept) => kept.lastReport && kept.lastReport.id !== '${previousReadId}' && !kept.isReading ? kept : null)`));
  const { lastReport, savingProblem } = await readAfter('none');

  assert.equal(savingProblem, null);
  assert.equal(lastReport.outcome, 'read');
  assert.equal(lastReport.orders_read, allOrders.length);
  assert.deepEqual(saved.map(({ url }) => url), ['/amazon_whole_foods_orders?on_conflict=id', '/amazon_order_reads?on_conflict=id']);
  assert.deepEqual(saved[0].rows, [
    { id: '112-0000001-0000001', ordered_on: '2026-12-21', total_cents: 9511, recognized_by: 'storeId', whole_foods_line: null },
    { id: '112-0000002-0000002', ordered_on: '2026-12-14', total_cents: 899, recognized_by: 'productText', whole_foods_line: '365 by Whole Foods Market, Dried Mango' },
  ]);
  assert.equal(saved[1].rows[0].outcome, 'read');
  const openTabs = (await send('Target.getTargets')).targetInfos.filter((target) => target.url.includes('amazon.com'));
  assert.equal(openTabs.length, 0, 'the Amazon tab is closed');

  isSignedOut = true;
  await evaluate(`document.getElementById('readNow').click()`);
  const signedOut = await readAfter(lastReport.id);
  assert.equal(signedOut.lastReport.outcome, 'signedOut');
  assert.equal(signedOut.lastGoodReadAt, lastReport.started_at);
  assert.equal(saved.at(-1).rows[0].outcome, 'signedOut');
  assert.equal(await evaluate('chrome.action.getBadgeText({})'), '!');

  isSignedOut = false;
  isRobotChecked = true;
  await evaluate(`document.getElementById('readNow').click()`);
  const robotChecked = await readAfter(signedOut.lastReport.id);
  assert.equal(robotChecked.lastReport.outcome, 'robotCheck');
  assert.equal(saved.at(-1).rows[0].outcome, 'robotCheck');
  // A day later the daily check opens nothing: the person has to.
  const loadsBefore = listLoads;
  const savesBefore = saved.length;
  await evaluate(`chrome.storage.local.set({ lastGoodReadAt: 0, lastAttemptAt: 0, unsentReads: [{ id: 'kept' }] })`);
  await evaluate(`chrome.alarms.create('check whether orders are due', { when: Date.now() + 100 })`);
  await until(() => saved.length > savesBefore);
  assert.equal(listLoads, loadsBefore);
});
