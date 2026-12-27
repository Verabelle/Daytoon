#!/usr/bin/env node
/**
 * Daytoon browser regression suite.
 *
 * Run `npm run build` first (the script serves web/ as-is). It starts its own
 * static server, mock Images Edits API and headless Chrome, and never talks to
 * the internet. Set CHROME_PATH if Chrome is installed in a non-standard place.
 */
import assert from 'node:assert/strict';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { createServer as createNetServer } from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { deflateSync } from 'node:zlib';
import { chromium } from 'playwright-core';
import {
  MAX_PHOTO_BYTES,
  MAX_PHOTO_MB,
  validatePhotoFile,
} from '../web/platform.js';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const fixture = (name) => path.join(root, 'tests', 'fixtures', name);
const tempDir = mkdtempSync(path.join(os.tmpdir(), 'daytoon-e2e-'));
const exportPath = path.join(tempDir, 'exported-backup.json');
const invalidPath = path.join(tempDir, 'invalid-backup.json');
writeFileSync(invalidPath, '{"version":1,"entries":[{"id":"broken"}]}', 'utf8');

const CRC_TABLE = new Uint32Array(256);
for (let n = 0; n < 256; n += 1) {
  let c = n;
  for (let k = 0; k < 8; k += 1) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  CRC_TABLE[n] = c >>> 0;
}

function crc32(buffer) {
  let c = 0xffffffff;
  for (const byte of buffer) c = CRC_TABLE[(c ^ byte) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const typeBytes = Buffer.from(type, 'ascii');
  const chunk = Buffer.alloc(12 + data.length);
  chunk.writeUInt32BE(data.length, 0);
  typeBytes.copy(chunk, 4);
  data.copy(chunk, 8);
  chunk.writeUInt32BE(crc32(Buffer.concat([typeBytes, data])), 8 + data.length);
  return chunk;
}

/**
 * A valid, deliberately uncompressed 2000×2000 RGB PNG (>10 MB). It proves a
 * photo that the old limit rejected is now decoded and normalised locally.
 */
function makeLargeValidPng(width = 2000, height = 2000) {
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header[8] = 8; // bit depth
  header[9] = 2; // RGB
  const scanlines = Buffer.alloc((width * 3 + 1) * height);
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    pngChunk('IHDR', header),
    pngChunk('IDAT', deflateSync(scanlines, { level: 0 })),
    pngChunk('IEND', Buffer.alloc(0)),
  ]);
}

function findChrome() {
  const candidates = [
    process.env.CHROME_PATH,
    'C:/Program Files/Google/Chrome/Application/chrome.exe',
    'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge',
    '/usr/bin/google-chrome',
    '/usr/bin/chromium',
    '/usr/bin/chromium-browser',
  ].filter(Boolean);
  const found = candidates.find((candidate) => existsSync(candidate));
  if (!found) throw new Error('Chrome was not found. Set CHROME_PATH to a Chrome or Edge executable.');
  return found;
}

function freePort() {
  return new Promise((resolve, reject) => {
    const probe = createNetServer();
    probe.unref();
    probe.on('error', reject);
    probe.listen(0, '127.0.0.1', () => {
      const { port } = probe.address();
      probe.close(() => resolve(port));
    });
  });
}

async function waitForHttp(url, timeout = 20_000) {
  const stop = Date.now() + timeout;
  while (Date.now() < stop) {
    try {
      const response = await fetch(url);
      if (response.ok) return;
    } catch {
      // Server not listening yet.
    }
    await new Promise((resolve) => setTimeout(resolve, 100));
  }
  throw new Error(`Timed out waiting for ${url}`);
}

async function startStaticServer() {
  const port = await freePort();
  const child = spawn(process.execPath, ['scripts/serve.mjs'], {
    cwd: root,
    env: { ...process.env, PORT: String(port) },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  let log = '';
  child.stdout.on('data', (chunk) => { log += chunk; });
  child.stderr.on('data', (chunk) => { log += chunk; });
  const url = `http://127.0.0.1:${port}`;
  await waitForHttp(url);
  return {
    url,
    stop: () => new Promise((resolve) => {
      if (child.exitCode !== null) return resolve();
      child.once('exit', () => resolve());
      child.kill();
    }),
  };
}

async function startMockAi() {
  const image = readFileSync(fixture('ai-cover.png')).toString('base64');
  const requests = [];
  const server = createServer(async (req, res) => {
    const cors = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'POST, OPTIONS',
      'Access-Control-Allow-Headers': 'Authorization, Content-Type, Accept',
    };
    if (req.method === 'OPTIONS') {
      res.writeHead(204, cors);
      res.end();
      return;
    }
    if (req.method !== 'POST') {
      res.writeHead(404, cors);
      res.end();
      return;
    }
    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    const body = Buffer.concat(chunks);
    const text = body.toString('latin1');
    const model = /name="model"\r\n\r\n([^\r]+)/.exec(text)?.[1] || '';
    const prompt = /name="prompt"\r\n\r\n([\s\S]*?)\r\n--/.exec(text)?.[1] || '';
    requests.push({
      authorization: req.headers.authorization === 'Bearer sk-e2e-secret' ? 'Bearer sk-***' : req.headers.authorization,
      model,
      promptLength: prompt.length,
      hasImage: text.includes('name="image"'),
      hasPrompt: text.includes('name="prompt"'),
      hasSize: /name="size"\r\n\r\n1024x1024\r\n/.test(text),
      hasN: /name="n"\r\n\r\n1\r\n/.test(text),
      leakedTitle: text.includes('AI 画下的奶茶'),
      leakedBody: text.includes('交给 AI'),
    });
    await new Promise((resolve) => setTimeout(resolve, 400));
    if (req.headers.authorization !== 'Bearer sk-e2e-secret') {
      res.writeHead(401, { ...cors, 'Content-Type': 'application/json' });
      res.end('{"error":{"message":"invalid key"}}');
      return;
    }
    res.writeHead(200, { ...cors, 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ created: 1, data: [{ b64_json: image }] }));
  });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const { port } = server.address();
  return {
    endpoint: `http://127.0.0.1:${port}/v1/images/edits`,
    requests,
    stop: () => new Promise((resolve) => server.close(resolve)),
  };
}

function norm(value) {
  return value.replace(/\s+/g, ' ').trim();
}

async function text(page, selector) {
  return norm(await page.locator(selector).first().innerText());
}

async function savedMark(page) {
  return (await page.locator('html').getAttribute('data-saved')) || '';
}

async function waitSavedAfter(page, before) {
  await page.waitForFunction(
    (previous) => Boolean(document.documentElement.dataset.saved) && document.documentElement.dataset.saved !== previous,
    before,
  );
}

async function newPage(browser, errors) {
  const context = await browser.newContext({
    viewport: { width: 1440, height: 1060 },
    timezoneId: 'Asia/Shanghai',
    acceptDownloads: true,
  });
  const page = await context.newPage();
  await page.clock.setFixedTime(new Date('2026-12-26T12:00:00+08:00'));
  page.on('pageerror', (error) => errors.push(`pageerror: ${error.message}`));
  page.on('console', (message) => {
    if (message.type() === 'error') errors.push(`console: ${message.text()}`);
  });
  return { context, page };
}

async function openApp(page, url) {
  await page.goto(url, { waitUntil: 'networkidle' });
  await page.waitForSelector('html[data-ready="true"]');
}

async function calendarFlow(browser, url, errors) {
  const { context, page } = await newPage(browser, errors);
  await openApp(page, url);

  assert.match(await page.locator('#month-title').innerText(), /十二月/);
  assert.equal(await page.locator('.month-year').innerText(), '2026');
  assert.equal(await page.locator('.day-cell').count(), 35);
  assert.equal(await page.locator('.day-cell.is-today .day-number').innerText(), '26');
  assert.equal(await page.locator('.day-cell.is-selected .day-number').innerText(), '26');
  assert.equal(await text(page, '.detail-title'), '第一口奶茶，是今天的句号');
  assert.match(await text(page, '.calendar-stats'), /7\s*篇日手帐.*1\s*篇周小结/);
  assert.equal(await page.locator('.week-ribbon.has-entry').count(), 1);

  // Month navigation leaves December and Today brings it back.
  await page.getByRole('button', { name: '上个月', exact: true }).click();
  assert.match(await text(page, '#month-title'), /十一月/);
  assert.equal(await text(page, '.detail-title'), '这一天还是一张白纸。');
  await page.getByRole('button', { name: '今天', exact: true }).click();
  assert.equal(await page.locator('.day-cell.is-selected .day-number').innerText(), '26');

  // Create a daily page without a photo.
  await page.locator('[data-date="2026-12-05"]').click();
  await page.getByRole('button', { name: /写这一天/ }).click();
  await page.waitForSelector('.editor-modal');
  assert.equal(await page.locator('#editor-heading').innerText(), '写这一天的日记');
  assert.equal(await page.locator('#save-entry').isDisabled(), true);
  await page.locator('#editor-title').fill('十二月的第五天');
  await page.locator('#editor-body').fill('今天试写了 Daytoon。\n原来把普通的一天记下来，也会很开心。');
  await page.locator('.mood-chip').filter({ hasText: '开心' }).click();
  assert.equal(await page.locator('.mood-chip[aria-pressed="true"]').count(), 1);
  assert.equal(await page.locator('#editor-title').inputValue(), '十二月的第五天');
  assert.equal(await page.locator('#save-entry').isEnabled(), true);
  let before = await savedMark(page);
  await page.getByRole('button', { name: '保存手帐', exact: true }).click();
  await page.waitForSelector('.editor-modal', { state: 'detached' });
  await waitSavedAfter(page, before);
  assert.equal(await text(page, '.detail-title'), '十二月的第五天');
  assert.match(await page.locator('.detail-body').innerText(), /原来把普通的一天记下来/);
  assert.match(await text(page, '.calendar-stats'), /8\s*篇日手帐/);
  assert.match(await page.locator('[data-date="2026-12-05"]').innerText(), /十二月的第五天/);

  await page.reload({ waitUntil: 'networkidle' });
  await page.waitForSelector('html[data-ready="true"]');
  await page.locator('[data-date="2026-12-05"]').click();
  assert.equal(await text(page, '.detail-title'), '十二月的第五天');

  // Dirty-close guard → continue → discard.
  await page.getByRole('button', { name: '编辑', exact: true }).click();
  await page.waitForSelector('.editor-modal');
  await page.locator('#editor-title').fill('十二月的第五天（修改中）');
  await page.getByRole('button', { name: '取消', exact: true }).click();
  await page.waitForSelector('.confirm-card');
  assert.equal(await page.locator('#confirm-title').innerText(), '要放下这篇手帐吗？');
  await page.getByRole('button', { name: '继续写', exact: true }).click();
  await page.waitForSelector('.editor-modal');
  assert.equal(await page.locator('#editor-title').inputValue(), '十二月的第五天（修改中）');
  await page.getByRole('button', { name: '关闭编辑器', exact: true }).click();
  await page.waitForSelector('.confirm-card');
  await page.getByRole('button', { name: '放弃修改', exact: true }).click();
  await page.waitForSelector('.editor-modal', { state: 'detached' });
  assert.equal(await text(page, '.detail-title'), '十二月的第五天');

  // Delete → keep → delete → gone.
  await page.getByRole('button', { name: '删除', exact: true }).click();
  await page.waitForSelector('.confirm-card');
  assert.equal(await page.locator('#confirm-title').innerText(), '删掉这篇手帐？');
  await page.locator('.confirm-card').getByRole('button', { name: '留着', exact: true }).click();
  await page.waitForSelector('.confirm-card', { state: 'detached' });
  assert.equal(await text(page, '.detail-title'), '十二月的第五天');
  await page.getByRole('button', { name: '删除', exact: true }).click();
  await page.waitForSelector('.confirm-card');
  before = await savedMark(page);
  await page.locator('.confirm-card').getByRole('button', { name: '删除', exact: true }).click();
  await page.waitForSelector('[data-empty-detail]');
  await waitSavedAfter(page, before);
  assert.equal(await text(page, '.detail-title'), '这一天还是一张白纸。');

  // Create a weekly roundup from its week ribbon.
  await page.locator('.week-ribbon[data-value="2026-12-07"]').click();
  await page.waitForSelector('.editor-modal');
  assert.equal(await page.locator('#editor-heading').innerText(), '写本周小结');
  assert.match(await page.locator('.editor-context').innerText(), /2026年12月7日 — 12月13日/);
  await page.locator('#editor-title').fill('一整周的小花与慢生活');
  await page.locator('#editor-body').fill('这周有花，有热汤，也有一点点偷懒。\n把七天折起来，刚好是一页。');
  await page.locator('.mood-chip').filter({ hasText: '平静' }).click();
  before = await savedMark(page);
  await page.getByRole('button', { name: '保存周记', exact: true }).click();
  await page.waitForSelector('.editor-modal', { state: 'detached' });
  await waitSavedAfter(page, before);
  const ribbon = page.locator('.week-ribbon.has-entry[data-value="2026-12-07"]');
  assert.match(norm(await ribbon.innerText()), /一整周的小花与慢生活/);
  assert.match(await text(page, '.detail-date-line'), /2026年12月7日 — 12月13日 · 本周小结/);
  assert.equal(await page.locator('.detail-card').getAttribute('data-detail-kind'), 'weekly');
  assert.match(await text(page, '.calendar-stats'), /2\s*篇周小结/);

  await page.reload({ waitUntil: 'networkidle' });
  await page.waitForSelector('html[data-ready="true"]');
  await page.locator('.week-ribbon.has-entry[data-value="2026-12-07"]').click();
  assert.equal(await text(page, '.detail-title'), '一整周的小花与慢生活');
  await page.getByRole('button', { name: '编辑', exact: true }).click();
  await page.waitForSelector('.editor-modal');
  assert.equal(await page.locator('#editor-heading').innerText(), '编辑周记');
  await page.getByRole('button', { name: '取消', exact: true }).click();
  await page.waitForSelector('.editor-modal', { state: 'detached' });
  await context.close();
  console.log('✓ calendar, daily CRUD, dirty guard, delete confirm, weekly roundup');
}

async function photoAndAiFlow(browser, url, mock, errors) {
  // Pure limits: exactly 200 MB is allowed; one byte more gets a clear error.
  assert.equal(MAX_PHOTO_MB, 200);
  assert.equal(MAX_PHOTO_BYTES, 200 * 1024 * 1024);
  assert.doesNotThrow(() => validatePhotoFile({ type: 'image/jpeg', size: MAX_PHOTO_BYTES }));
  assert.doesNotThrow(() => validatePhotoFile({ type: 'image/png', size: 50 * 1024 * 1024 }));
  assert.throws(() => validatePhotoFile({ type: 'image/jpeg', size: MAX_PHOTO_BYTES + 1 }), /超过 200 MB/);
  assert.throws(() => validatePhotoFile({ type: 'image/gif', size: 100 }), /只支持 JPG/);

  const { context, page } = await newPage(browser, errors);
  await openApp(page, url);

  // Settings: opt in explicitly and show a validation error when fields are empty.
  await page.getByRole('button', { name: '设置', exact: true }).click();
  await page.waitForSelector('.settings-modal');
  assert.equal(await page.locator('#ai-enabled').isChecked(), false);
  assert.equal(await page.locator('#ai-endpoint').inputValue(), 'https://api.openai.com/v1/images/edits');
  await page.locator('.switch-row').click();
  assert.equal(await page.locator('#ai-enabled').isChecked(), true);
  await page.getByRole('button', { name: '保存设置', exact: true }).click();
  await page.waitForSelector('.settings-form .form-error');
  assert.equal(await page.locator('.settings-form .form-error').innerText(), '启用 AI 前，请填写 API 地址、模型和密钥。');
  await page.locator('#ai-endpoint').fill(mock.endpoint);
  await page.locator('#ai-model').fill('mock-daytoon');
  await page.locator('#ai-key').fill('sk-e2e-secret');
  assert.equal(await page.locator('#ai-key').getAttribute('type'), 'password');
  let before = await savedMark(page);
  await page.getByRole('button', { name: '保存设置', exact: true }).click();
  await page.waitForSelector('.settings-modal', { state: 'detached' });
  await waitSavedAfter(page, before);

  // Upload, see the offline sticker, then explicitly ask AI for a new cover.
  await page.locator('[data-date="2026-12-05"]').click();
  await page.getByRole('button', { name: /写这一天/ }).click();
  await page.waitForSelector('.editor-modal');
  assert.match(await text(page, '.dropzone-copy small'), /200 MB/);

  // A valid upload larger than the old 10 MB ceiling is accepted and shrunk.
  const largePhoto = makeLargeValidPng();
  assert.ok(largePhoto.length > 10 * 1024 * 1024);
  assert.ok(largePhoto.length < MAX_PHOTO_BYTES);
  await page.locator('#photo-files').setInputFiles({
    name: 'large-photo.png',
    mimeType: 'image/png',
    buffer: largePhoto,
  });
  await page.waitForSelector('.photo-tile');
  assert.equal(await text(page, '.photo-count'), '1/6');
  assert.equal(await page.locator('.form-error').count(), 0);
  await page.locator('.photo-remove').click();
  await page.waitForFunction(() => document.querySelectorAll('.photo-tile').length === 0);
  assert.equal(await text(page, '.photo-count'), '0/6');

  await page.locator('#editor-title').fill('AI 画下的奶茶');
  await page.locator('#editor-body').fill('把这张照片交给 AI，看看它会画成什么样子。');
  await page.locator('#photo-files').setInputFiles(fixture('milk-tea.png'));
  await page.waitForSelector('.photo-tile');
  assert.equal(await text(page, '.photo-count'), '1/6');
  assert.match(await text(page, '.motif-chip[aria-pressed="true"]'), /奶茶/);
  assert.match(await page.locator('.cover-preview-frame img').getAttribute('src'), /assets\/demo-milk-tea\.svg$/);
  assert.equal(await page.getByRole('button', { name: /用 AI 再画一张/ }).isEnabled(), true);
  assert.equal(mock.requests.length, 0);
  await page.getByRole('button', { name: /用 AI 再画一张/ }).click();
  await page.waitForSelector('.ai-busy');
  await page.waitForFunction(() => document.querySelector('.cover-preview-caption')?.textContent.includes('AI 漫画封面'), null, { timeout: 15_000 });
  assert.match(await page.locator('.cover-preview-frame img').getAttribute('src'), /^data:image\/webp;base64,/);
  assert.equal(mock.requests.length, 1);
  const request = mock.requests[0];
  assert.equal(request.authorization, 'Bearer sk-***');
  assert.equal(request.model, 'mock-daytoon');
  assert.equal(request.hasImage && request.hasPrompt && request.hasSize && request.hasN, true);
  assert.ok(request.promptLength > 20);
  assert.equal(request.leakedTitle, false);
  assert.equal(request.leakedBody, false);
  assert.match(await text(page, '.toast'), /AI 漫画已贴进封面/);

  before = await savedMark(page);
  await page.locator('#save-entry').click();
  await page.waitForSelector('.editor-modal', { state: 'detached' });
  await waitSavedAfter(page, before);
  assert.match(await text(page, '.detail-source'), /封面由 AI 绘制/);
  assert.equal(await page.locator('.detail-photo').count(), 1);
  await page.reload({ waitUntil: 'networkidle' });
  await page.waitForSelector('html[data-ready="true"]');
  await page.locator('[data-date="2026-12-05"]').click();
  assert.equal(await text(page, '.detail-title'), 'AI 画下的奶茶');
  assert.match(await page.locator('.detail-cover img').getAttribute('src'), /^data:image\/webp;base64,/);
  assert.equal(await page.locator('.detail-photo').count(), 1);

  // Export is owned-pages-only and leaves settings/secrets behind.
  await page.getByRole('button', { name: '设置', exact: true }).click();
  await page.waitForSelector('.settings-modal');
  assert.match(await text(page, '.settings-data .settings-state'), /1\s*篇自己的手帐/);
  const downloadPromise = page.waitForEvent('download');
  await page.getByRole('button', { name: '导出全部备份', exact: true }).click();
  const download = await downloadPromise;
  assert.equal(download.suggestedFilename(), 'daytoon-backup-2026-12-26.json');
  await download.saveAs(exportPath);
  const raw = readFileSync(exportPath, 'utf8');
  const bundle = JSON.parse(raw);
  assert.equal(bundle.version, 1);
  assert.equal(bundle.entries.length, 1);
  assert.equal(bundle.entries[0].id, 'd_2026-12-05');
  assert.equal(bundle.entries[0].kind, 'daily');
  assert.equal(bundle.entries[0].is_demo, false);
  assert.match(bundle.entries[0].photos[0].url, /^data:image\/webp;base64,/);
  assert.deepEqual(Object.keys(bundle).sort(), ['entries', 'version']);
  assert.equal(raw.includes('sk-e2e-secret'), false);
  assert.equal(raw.includes('api_key'), false);
  assert.equal(raw.includes(mock.endpoint), false);
  assert.equal(raw.includes('第一口奶茶'), false);
  await context.close();
  console.log('✓ 200 MB photo limit (>10 MB upload accepted), offline sticker, opt-in AI cover with mocked HTTP, private export');
}

async function searchAndBackupFlow(browser, url, errors) {
  const { context, page } = await newPage(browser, errors);
  await openApp(page, url);

  await page.getByRole('button', { name: '搜索手帐', exact: true }).click();
  await page.waitForSelector('.search-modal');
  assert.equal(await page.evaluate(() => document.activeElement?.id), 'search-input');
  assert.match(await text(page, '.search-empty'), /输入关键词，翻一翻过去的日子/);
  await page.locator('#search-input').fill('今天');
  await page.waitForSelector('.search-result');
  assert.equal(await text(page, '.search-count'), '找到 3 篇手帐');
  assert.equal(await page.locator('#search-input').getAttribute('aria-activedescendant'), 'search-option-0');
  await page.keyboard.press('ArrowDown');
  assert.equal(await page.locator('#search-input').getAttribute('aria-activedescendant'), 'search-option-1');
  const chosenTitle = await page.locator('.search-result.is-active .search-result-title').innerText();
  await page.keyboard.press('Enter');
  await page.waitForSelector('.search-modal', { state: 'detached' });
  assert.equal(await text(page, '.detail-title'), chosenTitle);

  await page.keyboard.press('/');
  await page.waitForSelector('.search-modal');
  await page.locator('#search-input').fill('没有这样的日记');
  await page.waitForSelector('.search-no-result');
  assert.match(await text(page, '.search-empty'), /没有找到相关手帐.*换个关键词试试/);
  await page.getByRole('button', { name: '清空搜索' }).click();
  assert.equal(await page.locator('#search-input').inputValue(), '');
  await page.keyboard.press('Escape');
  await page.waitForSelector('.search-modal', { state: 'detached' });
  await page.keyboard.press('Control+k');
  await page.waitForSelector('.search-modal');
  await page.keyboard.press('Escape');
  await page.waitForSelector('.search-modal', { state: 'detached' });

  // Clear everything, reload into first-run, then bring the backup back.
  await page.getByRole('button', { name: '设置', exact: true }).click();
  await page.waitForSelector('.settings-modal');
  await page.getByRole('button', { name: '清空全部手帐', exact: true }).click();
  await page.waitForSelector('.confirm-card');
  assert.equal(await page.locator('#confirm-title').innerText(), '清空整本手帐？');
  let before = await savedMark(page);
  await page.getByRole('button', { name: '全部清空', exact: true }).click();
  await waitSavedAfter(page, before);
  assert.match(await text(page, '.settings-data .settings-state'), /0\s*篇自己的手帐/);
  await page.getByRole('button', { name: '取消', exact: true }).click();
  await page.waitForSelector('.settings-modal', { state: 'detached' });
  await page.getByRole('button', { name: '今天', exact: true }).click();
  assert.equal(await text(page, '.detail-title'), '今天，想留下点什么？');
  await page.reload({ waitUntil: 'networkidle' });
  await page.waitForSelector('html[data-ready="true"]');
  assert.equal(await text(page, '.detail-title'), '今天，想留下点什么？');
  assert.equal(await page.locator('.demo-strip').count(), 0);

  await page.getByRole('button', { name: '设置', exact: true }).click();
  await page.waitForSelector('.settings-modal');
  await page.locator('#backup-file').setInputFiles(invalidPath);
  await page.waitForSelector('.settings-form .form-error');
  assert.equal(await page.locator('.settings-form .form-error').innerText(), '这不是有效的 Daytoon 备份，请选择正确的 JSON 文件。');
  before = await savedMark(page);
  await page.locator('#backup-file').setInputFiles(exportPath);
  await page.waitForSelector('#toast');
  assert.match(await text(page, '#toast'), /备份已导入：新增 1 篇，更新 0 篇，保留本机 0 篇/);
  await waitSavedAfter(page, before);
  assert.match(await text(page, '.settings-data .settings-state'), /1\s*篇自己的手帐/);
  await page.getByRole('button', { name: '取消', exact: true }).click();
  await page.waitForSelector('.settings-modal', { state: 'detached' });
  assert.match(await text(page, '.calendar-stats'), /1\s*篇日手帐.*0\s*篇周小结/);
  await page.locator('[data-date="2026-12-05"]').click();
  assert.equal(await text(page, '.detail-title'), 'AI 画下的奶茶');
  assert.equal(await page.locator('.detail-photo').count(), 1);
  assert.match(await page.locator('.detail-cover img').getAttribute('src'), /^data:image\/webp;base64,/);
  await page.reload({ waitUntil: 'networkidle' });
  await page.waitForSelector('html[data-ready="true"]');
  await page.locator('[data-date="2026-12-05"]').click();
  assert.equal(await text(page, '.detail-title'), 'AI 画下的奶茶');
  assert.equal(await page.locator('.detail-photo').count(), 1);
  await context.close();
  console.log('✓ search keyboard flow, clear-all, first-run persistence, invalid import, backup restore');
}

let server;
let mockServer;
let browser;
try {
  mockServer = await startMockAi();
  server = await startStaticServer();
  browser = await chromium.launch({ executablePath: findChrome(), headless: true });
  const errors = [];
  await calendarFlow(browser, server.url, errors);
  await photoAndAiFlow(browser, server.url, mockServer, errors);
  await searchAndBackupFlow(browser, server.url, errors);
  assert.deepEqual(errors, [], `Unexpected browser errors: ${errors.join('; ')}`);
  console.log('Daytoon e2e: all 3 scenarios passed.');
} finally {
  await browser?.close().catch(() => {});
  await server?.stop().catch(() => {});
  await mockServer?.stop().catch(() => {});
  rmSync(tempDir, { recursive: true, force: true });
}
