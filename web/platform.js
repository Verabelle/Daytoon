/**
 * Daytoon's browser boundary.
 *
 * Everything product-shaped (entries, dates, validation, search, rendering,
 * the local cartoon studio) lives in MoonBit. This file only holds the things
 * a compiled language cannot own directly: IndexedDB, the file picker,
 * canvas colour sampling, downloads, and the optional AI fetch.
 */

const DB_NAME = 'daytoon-db';
const STORE_NAME = 'kv';
const SNAPSHOT_KEY = 'snapshot';
/** Per-photo upload limit. Stored copies are re-encoded far smaller anyway. */
export const MAX_PHOTO_MB = 200;
export const MAX_PHOTO_BYTES = MAX_PHOTO_MB * 1024 * 1024;
const ALLOWED_PHOTO_TYPES = new Map([
  ['image/jpeg', 'jpg'],
  ['image/png', 'png'],
  ['image/webp', 'webp'],
]);

export class StorageError extends Error {
  constructor(message, cause) {
    super(message);
    this.name = 'StorageError';
    this.cause = cause;
  }
}

export class PhotoError extends Error {
  constructor(message) {
    super(message);
    this.name = 'PhotoError';
  }
}

export class AiError extends Error {
  constructor(message) {
    super(message);
    this.name = 'AiError';
  }
}

export function todayLocal(date = new Date()) {
  return [
    date.getFullYear(),
    String(date.getMonth() + 1).padStart(2, '0'),
    String(date.getDate()).padStart(2, '0'),
  ].join('-');
}

export function nowIso(date = new Date()) {
  return date.toISOString();
}

export function newId(prefix = 'id') {
  if (globalThis.crypto?.randomUUID) return `${prefix}_${crypto.randomUUID()}`;
  return `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2)}`;
}

/* ------------------------------------------------------------------ */
/* Local snapshot storage · IndexedDB, no server, no account            */
/* ------------------------------------------------------------------ */

let dbPromise = null;

function openDatabase() {
  if (dbPromise) return dbPromise;
  if (!globalThis.indexedDB) {
    return Promise.reject(new StorageError('IndexedDB is unavailable'));
  }
  dbPromise = new Promise((resolve, reject) => {
    let request;
    try {
      request = indexedDB.open(DB_NAME, 1);
    } catch (cause) {
      reject(new StorageError('Could not open local storage', cause));
      return;
    }
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains(STORE_NAME)) db.createObjectStore(STORE_NAME);
    };
    request.onsuccess = () => {
      const db = request.result;
      db.onversionchange = () => db.close();
      resolve(db);
    };
    request.onerror = () => reject(new StorageError('Could not open local storage', request.error));
    request.onblocked = () => reject(new StorageError('Local storage is blocked by another tab'));
  });
  dbPromise.catch(() => {
    dbPromise = null;
  });
  return dbPromise;
}

function requestResult(request) {
  return new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

function transactionDone(tx) {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
    tx.onabort = () => reject(tx.error || new Error('Transaction aborted'));
  });
}

export async function loadSnapshot() {
  const db = await openDatabase();
  const tx = db.transaction(STORE_NAME, 'readonly');
  const value = await requestResult(tx.objectStore(STORE_NAME).get(SNAPSHOT_KEY));
  return typeof value === 'string' ? value : '';
}

export async function saveSnapshot(snapshot) {
  const db = await openDatabase();
  const tx = db.transaction(STORE_NAME, 'readwrite');
  tx.objectStore(STORE_NAME).put(snapshot, SNAPSHOT_KEY);
  await transactionDone(tx);
}

export async function clearSnapshot() {
  const db = await openDatabase();
  const tx = db.transaction(STORE_NAME, 'readwrite');
  tx.objectStore(STORE_NAME).delete(SNAPSHOT_KEY);
  await transactionDone(tx);
}

/* ------------------------------------------------------------------ */
/* Photos · private local size normalisation + a small colour palette   */
/* ------------------------------------------------------------------ */

function dataUrlToBlob(dataUrl) {
  const [header, encoded] = dataUrl.split(',');
  const mime = /^data:([^;]+)/.exec(header)?.[1] || 'application/octet-stream';
  const binary = atob(encoded || '');
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
  return new Blob([bytes], { type: mime });
}

async function decodeFile(file) {
  if (typeof createImageBitmap === 'function') {
    try {
      return await createImageBitmap(file);
    } catch {
      // Fall through to an <img> decode for browsers or formats that need it.
    }
  }
  const url = URL.createObjectURL(file);
  try {
    return await new Promise((resolve, reject) => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = () => reject(new Error('decode failed'));
      image.src = url;
    });
  } finally {
    URL.revokeObjectURL(url);
  }
}

function channelHex(value) {
  return Math.max(0, Math.min(255, Math.round(value))).toString(16).padStart(2, '0');
}

function rgbToHex(r, g, b) {
  return `#${channelHex(r)}${channelHex(g)}${channelHex(b)}`;
}

/**
 * Quantise the photo into a handful of representative colours. This is not
 * semantic recognition; it simply gives the MoonBit offline illustrator a
 * palette that feels like it came from the user's own photo.
 */
function extractPalette(source) {
  const sample = document.createElement('canvas');
  sample.width = 40;
  sample.height = 40;
  const ctx = sample.getContext('2d', { willReadFrequently: true });
  if (!ctx) return ['#F6BD60', '#EE7863', '#93B49C', '#89B2C1'];
  ctx.drawImage(source, 0, 0, 40, 40);
  let pixels;
  try {
    pixels = ctx.getImageData(0, 0, 40, 40).data;
  } catch {
    return ['#F6BD60', '#EE7863', '#93B49C', '#89B2C1'];
  }
  const buckets = new Map();
  for (let i = 0; i < pixels.length; i += 4) {
    const alpha = pixels[i + 3];
    if (alpha < 96) continue;
    const r = pixels[i];
    const g = pixels[i + 1];
    const b = pixels[i + 2];
    if (r > 248 && g > 248 && b > 248) continue;
    const key = ((r >> 5) << 10) | ((g >> 5) << 5) | (b >> 5);
    let bucket = buckets.get(key);
    if (!bucket) {
      bucket = { count: 0, r: 0, g: 0, b: 0 };
      buckets.set(key, bucket);
    }
    bucket.count += 1;
    bucket.r += r;
    bucket.g += g;
    bucket.b += b;
  }
  const sorted = [...buckets.values()]
    .map((b) => ({ r: b.r / b.count, g: b.g / b.count, b: b.b / b.count, count: b.count }))
    .sort((a, b) => b.count - a.count);
  const selected = [];
  for (const colour of sorted) {
    const farEnough = selected.every((other) => {
      const dr = colour.r - other.r;
      const dg = colour.g - other.g;
      const db = colour.b - other.b;
      return dr * dr + dg * dg + db * db > 42 * 42;
    });
    if (farEnough) selected.push(colour);
    if (selected.length === 4) break;
  }
  const fallback = [
    { r: 246, g: 189, b: 96 },
    { r: 238, g: 120, b: 99 },
    { r: 147, g: 180, b: 156 },
    { r: 137, g: 178, b: 193 },
  ];
  let fallbackIndex = 0;
  while (selected.length < 4) selected.push(fallback[fallbackIndex++]);
  return selected.map((c) => rgbToHex(c.r, c.g, c.b));
}

/**
 * Check the two rules that depend only on the selected file's metadata.
 * Kept pure so the limits can also be exercised without a browser.
 */
export function validatePhotoFile(file) {
  const mime = (file.type || '').toLowerCase();
  if (!ALLOWED_PHOTO_TYPES.has(mime)) throw new PhotoError('只支持 JPG、PNG 或 WebP 图片。');
  if (file.size > MAX_PHOTO_BYTES) {
    throw new PhotoError(`这张照片超过 ${MAX_PHOTO_MB} MB，请换一张小一点的。`);
  }
}

/**
 * Validate + normalise one upload in the browser. Longest edge <= 960 px,
 * stripped of EXIF, kept as a small local WebP/JPEG data URL.
 */
export async function normalizePhoto(file) {
  validatePhotoFile(file);
  let image;
  try {
    image = await decodeFile(file);
  } catch {
    throw new PhotoError('这张照片打不开，请换一张试试。');
  }
  const width = image.width || image.naturalWidth;
  const height = image.height || image.naturalHeight;
  if (!width || !height) {
    image.close?.();
    throw new PhotoError('这张照片打不开，请换一张试试。');
  }
  try {
    const scale = Math.min(1, 960 / Math.max(width, height));
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(width * scale));
    canvas.height = Math.max(1, Math.round(height * scale));
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('2d context unavailable');
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
    let url = canvas.toDataURL('image/webp', 0.82);
    if (!url.startsWith('data:image/webp')) url = canvas.toDataURL('image/jpeg', 0.82);
    const palette = extractPalette(canvas);
    const rawName = (file.name || '照片').replace(/[\\/]/g, '').slice(0, 80) || '照片';
    return { url, palette, name: rawName };
  } catch {
    throw new PhotoError('这张照片打不开，请换一张试试。');
  } finally {
    image.close?.();
  }
}

/* ------------------------------------------------------------------ */
/* Optional AI illustration · direct, opt-in OpenAI-compatible request  */
/* ------------------------------------------------------------------ */

async function squarePng(dataUrl) {
  const bitmap = await createImageBitmap(await dataUrlToBlob(dataUrl));
  try {
    const side = Math.min(bitmap.width, bitmap.height);
    const startX = Math.floor((bitmap.width - side) / 2);
    const startY = Math.floor((bitmap.height - side) / 2);
    const canvas = document.createElement('canvas');
    canvas.width = 1024;
    canvas.height = 1024;
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('2d context unavailable');
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(bitmap, startX, startY, side, side, 0, 0, 1024, 1024);
    const blob = await new Promise((resolve) => canvas.toBlob(resolve, 'image/png'));
    if (!blob) throw new Error('could not encode main image');
    return blob;
  } finally {
    bitmap.close?.();
  }
}

async function normaliseAiCover(dataUrl) {
  let bitmap;
  try {
    bitmap = await createImageBitmap(await dataUrlToBlob(dataUrl));
  } catch {
    throw new AiError('服务返回了看不懂的结果。');
  }
  try {
    if (!bitmap.width || !bitmap.height) throw new Error('empty image');
    const scale = Math.min(1, 768 / Math.max(bitmap.width, bitmap.height));
    const canvas = document.createElement('canvas');
    canvas.width = Math.max(1, Math.round(bitmap.width * scale));
    canvas.height = Math.max(1, Math.round(bitmap.height * scale));
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('2d context unavailable');
    ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL('image/webp', 0.9);
  } catch {
    throw new AiError('服务返回了看不懂的结果。');
  } finally {
    bitmap.close?.();
  }
}

/**
 * request: { endpoint, model, prompt, api_key, image }
 * Only the main photo goes to the user's chosen endpoint, and only after the
 * explicit "用 AI 再画一张" button. No retries are attempted here.
 */
export async function generateAiImage(request, signal) {
  let imageBlob;
  try {
    imageBlob = await squarePng(request.image);
  } catch {
    throw new AiError('还没有配置好 AI，请检查设置。');
  }
  const form = new FormData();
  form.append('model', request.model);
  form.append('image', imageBlob, 'daytoon-main.png');
  form.append('prompt', request.prompt);
  form.append('n', '1');
  form.append('size', '1024x1024');
  let response;
  try {
    response = await fetch(request.endpoint, {
      method: 'POST',
      headers: { Authorization: `Bearer ${request.api_key}`, Accept: 'application/json' },
      body: form,
      signal,
    });
  } catch (error) {
    if (error?.name === 'AbortError') throw error;
    throw new AiError('连不上这个 API 地址，请检查地址、网络或跨域设置。');
  }
  if (!response.ok) {
    if (response.status === 401 || response.status === 403) {
      throw new AiError('密钥被拒绝了，请检查设置。');
    }
    if (response.status === 429) throw new AiError('AI 有点忙，请稍后再试。');
    if ([400, 404, 422].includes(response.status)) {
      throw new AiError('服务没有接受这次请求，请检查模型名称和 API 地址。');
    }
    if (response.status >= 500) throw new AiError('服务出了点问题，请稍后再试。');
    throw new AiError('服务没有接受这次请求，请检查模型名称和 API 地址。');
  }
  let payload;
  try {
    payload = await response.json();
  } catch {
    throw new AiError('服务返回了看不懂的结果。');
  }
  const encoded = payload?.data?.[0]?.b64_json;
  if (typeof encoded !== 'string' || encoded.length < 32) {
    throw new AiError('服务返回了看不懂的结果。');
  }
  try {
    atob(encoded);
  } catch {
    throw new AiError('服务返回了看不懂的结果。');
  }
  return normaliseAiCover(`data:image/png;base64,${encoded}`);
}

/* ------------------------------------------------------------------ */
/* Small browser helpers                                                */
/* ------------------------------------------------------------------ */

export function downloadText(filename, text, mime = 'application/json') {
  const blob = new Blob([text], { type: `${mime};charset=utf-8` });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  link.rel = 'noopener';
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 4000);
}

/**
 * A rare failure toast for storage/network plumbing that happens outside a
 * MoonBit state transition. Normal UI toasts are rendered by MoonBit.
 */
export function systemToast(message) {
  const element = document.createElement('div');
  element.className = 'system-toast';
  element.setAttribute('role', 'alert');
  element.textContent = message;
  document.body.append(element);
  setTimeout(() => element.remove(), 4200);
}
