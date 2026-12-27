// Daytoon's browser seam. Diary rules, state transitions and every piece of
// markup live in MoonBit (app/*.mbt), compiled to ./vendor/daytoon.js.
import * as daytoon from './vendor/daytoon.js';
import {
  AiError,
  downloadText,
  generateAiImage,
  loadSnapshot,
  normalizePhoto,
  PhotoError,
  saveSnapshot,
  systemToast,
  todayLocal,
  nowIso,
} from './platform.js';

const root = document.getElementById('app');
let saveChain = Promise.resolve();
let savedRevision = 0;
let started = false;
let aiJob = null;
let aiJobSeq = 0;
let returnFocusKey = null;

function topModal() {
  const layers = root.querySelectorAll('.modal-layer');
  return layers.length ? layers[layers.length - 1] : null;
}

function byFocusKey(key, scope = root) {
  if (!key) return null;
  return [...scope.querySelectorAll('[data-focus]')].find((node) => node.dataset.focus === key) || null;
}

function captureFocus() {
  const active = document.activeElement;
  if (!active || !root.contains(active)) return null;
  const record = { key: active.dataset?.focus || '', selectionStart: null, selectionEnd: null };
  if (typeof active.selectionStart === 'number' && typeof active.selectionEnd === 'number') {
    record.selectionStart = active.selectionStart;
    record.selectionEnd = active.selectionEnd;
  }
  return record;
}

function restoreFocus(record) {
  const modal = topModal();
  let target = null;
  if (modal) {
    if (record?.key) target = byFocusKey(record.key, modal);
    if (!target) target = modal.querySelector('[data-autofocus="true"]');
    if (!target) target = modal;
  } else {
    if (record?.key) target = byFocusKey(record.key);
    if (!target && returnFocusKey) target = byFocusKey(returnFocusKey);
  }
  if (!target) return;
  target.focus({ preventScroll: true });
  if (
    record &&
    record.selectionStart !== null &&
    typeof target.setSelectionRange === 'function' &&
    (target.tagName === 'TEXTAREA' || target.tagName === 'INPUT')
  ) {
    try {
      target.setSelectionRange(record.selectionStart, record.selectionEnd);
    } catch {
      // Some input types (e.g. email) do not support selection ranges.
    }
  }
}

function updateDynamicUi() {
  const editor = root.querySelector('form[data-form="editor"]');
  if (editor) {
    const title = editor.querySelector('[name="title"]');
    const body = editor.querySelector('[name="body"]');
    const count = root.querySelector('#body-count');
    const save = root.querySelector('#save-entry');
    if (count && body) count.textContent = `${[...body.value].length} / 5000`;
    if (save && title && body) {
      const hasPhoto = Boolean(root.querySelector('[data-photo-tile]'));
      save.disabled = !(title.value.trim() || body.value.trim() || hasPhoto);
    }
  }
}

function afterRender(previousFocus) {
  document.body.classList.toggle('modal-open', Boolean(root.querySelector('.modal-layer')));
  restoreFocus(previousFocus);
  updateDynamicUi();
  const toast = root.querySelector('#toast');
  if (toast) setTimeout(() => toast.remove(), 4200);
}

function show(html, previousFocus = captureFocus()) {
  root.innerHTML = html;
  afterRender(previousFocus);
}

function syncEditor() {
  const form = root.querySelector('form[data-form="editor"]');
  if (!form) return;
  const title = form.querySelector('[name="title"]')?.value ?? '';
  const body = form.querySelector('[name="body"]')?.value ?? '';
  daytoon.daytoon_sync_editor(JSON.stringify({ title, body }));
}

function syncSettings() {
  const form = root.querySelector('form[data-form="settings"]');
  if (!form) return;
  const read = (name) => form.querySelector(`[name="${name}"]`);
  daytoon.daytoon_sync_settings(JSON.stringify({
    enabled: Boolean(read('enabled')?.checked),
    endpoint: read('endpoint')?.value ?? '',
    model: read('model')?.value ?? '',
    api_key: read('api_key')?.value ?? '',
    prompt: read('prompt')?.value ?? '',
  }));
}

function syncForms() {
  syncEditor();
  syncSettings();
}

function cancelAi() {
  aiJobSeq += 1;
  if (!aiJob) return;
  const job = aiJob;
  aiJob = null;
  clearTimeout(job.timer);
  job.controller.abort();
}

async function startAi(requestJson) {
  cancelAi();
  let request;
  try {
    request = JSON.parse(requestJson);
  } catch {
    return;
  }
  const controller = new AbortController();
  const job = {
    id: aiJobSeq,
    controller,
    timedOut: false,
    timer: setTimeout(() => {
      job.timedOut = true;
      controller.abort();
    }, 90_000),
  };
  aiJob = job;
  try {
    const cover = await generateAiImage(request, controller.signal);
    if (aiJob !== job) return;
    clearTimeout(job.timer);
    aiJob = null;
    syncForms();
    dispatch('ai-success', cover);
  } catch (error) {
    if (aiJob !== job) return;
    clearTimeout(job.timer);
    aiJob = null;
    syncForms();
    if (error?.name === 'AbortError') {
      if (job.timedOut) dispatch('ai-error', '等了太久，AI 还没画完。');
    } else {
      const message = error instanceof AiError ? error.message : '服务出了点问题，请稍后再试。';
      if (!(error instanceof AiError)) console.error('Daytoon AI request failed', error);
      dispatch('ai-error', message);
    }
  }
}

function dispatch(action, payload = '', options = {}) {
  const previous = captureFocus();
  const openedFromMain = !topModal() &&
    ['new-daily', 'new-weekly', 'edit-entry', 'open-settings', 'open-search', 'delete-entry', 'clear-demo', 'clear-all'].includes(action);
  if (openedFromMain && previous?.key) returnFocusKey = previous.key;
  let html;
  try {
    html = daytoon.daytoon_dispatch(action, payload, nowIso());
  } catch (error) {
    console.error(error);
    return;
  }
  show(html, previous);
  if (options.persist !== false && !action.startsWith('search-')) queuePersist();
  if (!root.querySelector('.editor-layer') && aiJob) cancelAi();
  const aiRequest = daytoon.daytoon_ai_request();
  if (aiRequest) void startAi(aiRequest);
}

async function ingestPhotos(fileList) {
  const files = Array.from(fileList || []);
  if (!files.length) return;
  syncEditor();
  for (const file of files) {
    try {
      const photo = await normalizePhoto(file);
      syncEditor();
      const html = daytoon.daytoon_add_photo(JSON.stringify(photo));
      show(html, null);
      queuePersist();
    } catch (error) {
      const message = error instanceof PhotoError
        ? error.message
        : '这张照片打不开，请换一张试试。';
      if (!(error instanceof PhotoError)) console.error('Daytoon could not read a photo', error);
      syncEditor();
      dispatch('photo-error', message);
    }
  }
}

function exportBackup() {
  syncForms();
  let text;
  try {
    text = daytoon.daytoon_export_json();
  } catch (error) {
    console.error('Daytoon could not prepare the export', error);
    dispatch('storage-error', '');
    return;
  }
  let parsed;
  try {
    parsed = JSON.parse(text);
  } catch {
    dispatch('storage-error', '');
    return;
  }
  if (!Array.isArray(parsed.entries) || parsed.entries.length === 0) {
    dispatch('export-empty', '');
    return;
  }
  downloadText(`daytoon-backup-${todayLocal()}.json`, text, 'application/json');
  dispatch('export-ok', '', { persist: false });
}

async function importBackup(file) {
  let text = '';
  try {
    text = await file.text();
  } catch (error) {
    console.error('Daytoon could not read the backup file', error);
  }
  syncForms();
  dispatch('import-backup', text);
}

function queuePersist() {
  if (!started) return;
  const snapshot = daytoon.daytoon_snapshot();
  saveChain = saveChain
    .then(() => saveSnapshot(snapshot))
    .then(() => {
      savedRevision += 1;
      document.documentElement.dataset.saved = String(savedRevision);
    })
    .catch((error) => {
      console.error('Daytoon could not save locally', error);
      systemToast('没能保存到这台设备，请检查浏览器的存储空间后重试。');
    });
}

function showStorageError() {
  root.innerHTML = [
    '<main class="storage-error-screen"><section class="storage-error-card">',
    '<img src="assets/logo-mark.svg" alt="" width="66" height="66">',
    '<p class="modal-kicker">YOUR LITTLE HANDBOOK</p>',
    '<h1>手帐本暂时打不开。</h1>',
    '<p>浏览器没能打开本地存储。请关闭无痕模式，或换用最新版浏览器后再试。</p>',
    '<button type="button" class="btn btn-primary" id="storage-retry">重新尝试</button>',
    '</section></main>',
  ].join('');
  document.documentElement.dataset.ready = 'true';
  document.getElementById('storage-retry')?.addEventListener('click', boot);
}

async function boot() {
  started = false;
  try {
    const saved = await loadSnapshot();
    const html = daytoon.daytoon_boot(saved, todayLocal());
    show(html, null);
    started = true;
    document.documentElement.dataset.ready = 'true';
  } catch (error) {
    console.error('Daytoon could not open local storage', error);
    showStorageError();
  }
}

root.addEventListener('click', (event) => {
  const reveal = event.target.closest('#key-reveal');
  if (reveal) {
    const input = root.querySelector('#ai-key');
    if (!input) return;
    const show = input.type === 'password';
    input.type = show ? 'text' : 'password';
    reveal.textContent = show ? '隐藏' : '显示';
    reveal.setAttribute('aria-pressed', show ? 'true' : 'false');
    return;
  }
  const importButton = event.target.closest('#import-backup-button');
  if (importButton) {
    root.querySelector('#backup-file')?.click();
    return;
  }
  const trigger = event.target.closest('[data-action]');
  if (!trigger || !root.contains(trigger) || trigger.disabled) return;
  if (trigger.dataset.action === 'export-backup') {
    exportBackup();
    return;
  }
  if (trigger.dataset.action === 'cancel-ai') cancelAi();
  syncForms();
  dispatch(trigger.dataset.action, trigger.dataset.value || '');
});

root.addEventListener('submit', (event) => {
  const form = event.target.closest('form[data-form]');
  if (!form) return;
  event.preventDefault();
  if (form.dataset.form === 'editor') {
    syncEditor();
    dispatch('save-editor', '');
  } else if (form.dataset.form === 'settings') {
    syncSettings();
    dispatch('save-settings', '');
  }
});

let searchComposing = false;

root.addEventListener('compositionstart', (event) => {
  if (event.target.id === 'search-input') searchComposing = true;
});

root.addEventListener('compositionend', (event) => {
  if (event.target.id !== 'search-input') return;
  searchComposing = false;
  dispatch('search-set', event.target.value, { persist: false });
});

root.addEventListener('input', (event) => {
  if (event.target.id === 'search-input') {
    if (event.isComposing || searchComposing) return;
    dispatch('search-set', event.target.value, { persist: false });
  } else {
    updateDynamicUi();
  }
});

root.addEventListener('change', (event) => {
  const backupInput = event.target.closest?.('input[data-backup-input]');
  if (backupInput) {
    const file = backupInput.files?.[0];
    backupInput.value = '';
    if (file) void importBackup(file);
    return;
  }
  const input = event.target.closest?.('input[data-photo-input]');
  if (!input) return;
  const files = Array.from(input.files || []);
  input.value = '';
  void ingestPhotos(files);
});

root.addEventListener('dragover', (event) => {
  const zone = event.target.closest?.('[data-dropzone]');
  if (!zone) return;
  event.preventDefault();
  if (event.dataTransfer) event.dataTransfer.dropEffect = 'copy';
  zone.classList.add('is-dragging');
});

root.addEventListener('dragleave', (event) => {
  const zone = event.target.closest?.('[data-dropzone]');
  if (zone && !zone.contains(event.relatedTarget)) zone.classList.remove('is-dragging');
});

root.addEventListener('drop', (event) => {
  const zone = event.target.closest?.('[data-dropzone]');
  if (!zone) return;
  event.preventDefault();
  zone.classList.remove('is-dragging');
  void ingestPhotos(event.dataTransfer?.files);
});

function isTypingTarget(target) {
  if (!(target instanceof Element)) return false;
  return Boolean(target.closest('input, textarea, select, [contenteditable="true"]'));
}

document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') {
    if (root.querySelector('.confirm-layer')) {
      event.preventDefault();
      syncForms();
      dispatch('confirm-no', '');
    } else if (root.querySelector('.settings-layer')) {
      event.preventDefault();
      syncForms();
      dispatch('close-settings', '');
    } else if (root.querySelector('.search-layer')) {
      event.preventDefault();
      dispatch('close-search', '', { persist: false });
    } else if (root.querySelector('.editor-layer')) {
      event.preventDefault();
      syncForms();
      dispatch('close-editor', '');
    }
    return;
  }
  const searchOpen = Boolean(root.querySelector('.search-layer'));
  if (searchOpen && document.activeElement?.id === 'search-input') {
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault();
      dispatch('search-move', event.key === 'ArrowDown' ? 'down' : 'up', { persist: false });
      return;
    }
    if (event.key === 'Enter') {
      const active = root.querySelector('.search-result.is-active') || root.querySelector('.search-result');
      if (active) {
        event.preventDefault();
        dispatch('search-select', active.dataset.value || '', { persist: false });
      }
      return;
    }
  }
  if (!root.querySelector('.modal-layer')) {
    if (event.key === '/' && !isTypingTarget(event.target) && !event.ctrlKey && !event.metaKey && !event.altKey) {
      event.preventDefault();
      dispatch('open-search', '', { persist: false });
    } else if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
      event.preventDefault();
      dispatch('open-search', '', { persist: false });
    }
  }
});

document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'hidden') queuePersist();
});

boot();
