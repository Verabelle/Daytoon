// Daytoon's browser seam. Diary rules, state transitions and every piece of
// markup live in MoonBit (app/*.mbt), compiled to ./vendor/daytoon.js.
import * as daytoon from './vendor/daytoon.js';
import {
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
let started = false;

function byFocusKey(key) {
  if (!key) return null;
  return [...root.querySelectorAll('[data-focus]')].find((node) => node.dataset.focus === key) || null;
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
  let target = record ? byFocusKey(record.key) : null;
  if (!target) target = root.querySelector('[data-autofocus="true"]');
  if (!target && record?.key === 'brand') target = byFocusKey('brand');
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

function dispatch(action, payload = '') {
  const previous = captureFocus();
  let html;
  try {
    html = daytoon.daytoon_dispatch(action, payload, nowIso());
  } catch (error) {
    console.error(error);
    return;
  }
  show(html, previous);
  queuePersist();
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

function queuePersist() {
  if (!started) return;
  const snapshot = daytoon.daytoon_snapshot();
  saveChain = saveChain
    .then(() => saveSnapshot(snapshot))
    .then(() => {
      document.documentElement.dataset.saved = String(Date.now());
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
  const trigger = event.target.closest('[data-action]');
  if (!trigger || !root.contains(trigger) || trigger.disabled) return;
  syncEditor();
  dispatch(trigger.dataset.action, trigger.dataset.value || '');
});

root.addEventListener('submit', (event) => {
  const form = event.target.closest('form[data-form]');
  if (!form) return;
  event.preventDefault();
  if (form.dataset.form === 'editor') {
    syncEditor();
    dispatch('save-editor', '');
  }
});

root.addEventListener('input', () => updateDynamicUi());

root.addEventListener('change', (event) => {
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

document.addEventListener('keydown', (event) => {
  if (event.key === 'Escape') {
    if (root.querySelector('.confirm-layer')) {
      event.preventDefault();
      syncEditor();
      dispatch('confirm-no', '');
    } else if (root.querySelector('.editor-layer')) {
      event.preventDefault();
      syncEditor();
      dispatch('close-editor', '');
    }
  }
});

document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'hidden') queuePersist();
});

boot();
