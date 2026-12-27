# Daytoon architecture

## In one paragraph

MoonBit owns the diary. It defines the records, validates input, does calendar arithmetic, keeps the whole app state (entries, editor draft, search, settings, confirmations), and renders every screen as HTML. The browser owns only the platform: it loads and saves an opaque snapshot in IndexedDB, turns picked files into normalized photos, handles DOM events and focus, and sends an optional AI request. There is no application server.

```text
                 ┌────────────────────── MoonBit (JS target) ─────────────────────┐
 user action ──▶ │ app/boot.js → daytoon_dispatch(action, payload, now)           │
 picks file  ──▶ │ web/boot.js  → daytoon_sync_editor / daytoon_add_photo        │
                 │                → app_state mutation → render_app() → HTML       │
                 │ core/: date math · entry rules · search · stats · snapshot codec│
                 └───────────────────────────────┬────────────────────────────────┘
                                                 │ HTML string
                                                 ▼
                      web/boot.js updates #app, restores focus, toggles modal state
                      web/platform.js: IndexedDB, canvas, download, AI fetch
```

## Files and responsibilities

| Path | Language | Responsibility |
| --- | --- | --- |
| `core/types.mbt`, `core/date.mbt`, `core/entries.mbt`, `core/codec.mbt` | MoonBit | Pure domain: Gregorian dates and Monday-first grids, Entry/Photo/Snapshot types, validation, search, stats, motif guess, snapshot JSON. |
| `app/state.mbt` | MoonBit | `AppState`, `EditorState`, `AiConfig`, `SavedState`; one process-level state object. |
| `app/actions.mbt` | MoonBit | `daytoon_boot`, `daytoon_dispatch`, editor/settings sync, save, delete confirmation, export/import, temporal values passed in from JS. |
| `app/studio_bridge.mbt` | MoonBit | Photo addition/removal/main-photo promotion, offline sticker wardrobe, AI request payload, `daytoon_add_photo`. |
| `app/view_*.mbt` | MoonBit | HTML for the masthead, calendar, selected-day details, editor, settings, search palette, confirm dialogs, toasts. All user text is HTML-escaped. |
| `app/demo.mbt` | MoonBit | Eight illustrative sample pages anchored around today; every one has `is_demo = true`. |
| `web/boot.js` | JavaScript | Boot/load, event delegation, focus restoration, file input/drop, IndexedDB save queue, AI job lifecycle, undo/confirm keyboard handling. No domain rules. |
| `web/platform.js` | JavaScript | IndexedDB `kv/snapshot`, canvas photo normalization/palette sampling, AI `fetch` with multipart body and error mapping, download and system toast. |
| `web/app.css` | CSS | Paper design system, responsive layout, dialog and search styling. Self-hosted assets only; no external fonts/CDNs. |
| `web/assets/` | SVG | Original logo, wordmark, favicon, eight stickers and seven sample illustrations. |

## Data model

`core.Entry` is the saved page:

- `id` — stable canonical key: `d_YYYY-MM-DD` for daily pages, `w_YYYY-MM-DD` for weekly pages.
- `date` — local calendar date, never UTC-converted. Weekly pages are anchored to Monday.
- `kind` — `"daily"` or `"weekly"`.
- `title`, `body` — trimmed plain text; limits 60/5000 code points; either can be empty as long as another content field exists.
- `mood` — `"happy" | "calm" | "full" | "tired" | "down"` or `""`; labels/emojis are in `core`.
- `motif` — offline sticker key (`milktea`, `coffee`, `treat`, `flowers`, `cat`, `book`, `sunset`, `rain`).
- `photos` — up to six `Photo { url, palette, name }`; `photos[0]` is the main image.
- `cover` — a data URL or local `assets/…svg` path; `cover_source` is `"local" | "ai" | "sample"`.
- `created_at`, `updated_at` — ISO-like strings supplied by the browser; update is forced strictly newer when edited in the same millisecond.
- `is_demo` — sample content flag; removing demo pages filters only this flag.

The unique identity of a page is `(kind, date)`: one daily page and one weekly page can share a Monday. `core.upsert_entry` replaces by either id or `(kind,date)`. Deleting a daily does not affect a weekly that happens to share the date.

### Snapshots and backups

There are two JSON shapes, both produced by MoonBit:

1. **Local snapshot** (`SavedState` via `daytoon_snapshot()`): `{ version: 1, entries: Entry[], ai: AiConfig }`. JS treats it as an opaque string. It is the one record in IndexedDB `daytoon-db` / store `kv` / key `snapshot`. IndexedDB is the source of truth; every dispatch queues a sequential write and the tab queues another on `visibilitychange`.
2. **Backup envelope** (`@core.encode_snapshot` via `daytoon_export_json()`): `{ version: 1, entries: Entry[] }` containing only `is_demo = false` entries. Photos and covers are data URLs embedded in entries. AI config, API key and endpoint are not part of it.

`core.decode_snapshot` catches malformed JSON, version mismatch, invalid dates/kinds, non-Monday weekly anchors and over-six photo lists, returning `None`. `app.actions.merge_import` then merges valid entries by `(kind,date)`; a replacement happens only when the imported `updated_at` is strictly newer; ties keep local. The whole operation happens on the MoonBit state before one re-render, so a rejected import leaves everything untouched.

### First run, demo and clearing

With no saved snapshot, `daytoon_boot("", today)` seeds the sample hand-book relative to the browser's local today. The moment a mutation is dispatched, the snapshot is written. Clearing the demo leaves the real pages; clearing all leaves an intentional `entries: []` snapshot. Because that snapshot exists and is non-empty JSON, reload does not treat it as first run and never re-adds samples automatically.

## Request lifecycle

```
click [data-action] / change photo / input search / submit form
        │
        ├─ web/boot.js syncEditor() & syncSettings()  (MoonBit receives current DOM fields)
        ├─ if action is photo/AI/export, dedicated bridge runs first
        ├─ daytoon_dispatch(action, payload, nowIso())
        │      └─ dispatcher mutates app_state → render_app() returns HTML
        ├─ replace #app.innerHTML, restore focus within the top modal
        ├─ queuePersist() → daytoon_snapshot() → IndexedDB put
        └─ if daytoon_ai_request() is non-empty → startAi(request)
```

`daytoon_sync_editor` updates title/body only; chips use explicit dispatcher actions. `daytoon_sync_settings` updates the draft settings. DOM text fields are not re-rendered on each keystroke, so Chinese IME input stays comfortable; search re-renders after composition ends. State is changed only by these functions, which makes the rules unit-testable in MoonBit without a browser.

Focus is restored inside the topmost `.modal-layer` only; opening a modal from the background does not leave focus behind it. Closing the last modal returns focus to the recorded trigger when possible. Escape closes the topmost dialog (or cancels confirm) and search has arrow/Enter listbox navigation.

## Photo pipeline

`web/platform.js.normalizePhoto(file)` checks MIME and the per-photo upload limit (`MAX_PHOTO_BYTES`, 200 MB since commit 11), decodes with `createImageBitmap` (fallback `<img>`), draws into a canvas with longest edge ≤ 960, and encodes WebP/JPEG. The original file is never persisted; the limit only governs how large an upload the browser will decode before producing the small local copy. Nothing reads EXIF. A small colour histogram from a 40×40 sample provides up to four representative hex colours stored in `Photo.palette`; it is intentionally simple and not semantic recognition.

`daytoon_add_photo` runs in MoonBit: max six, appends the photo, and if it is the first image guesses a motif from title+body and chooses the corresponding original sticker (`assets/demo-*.svg`) as the cover. Changing motif after that changes the sticker. Removing the main photo promotes the next image and selects its sticker anew; removing the final photo clears the cover. `daytoon_add_photo` is the only photo-mutation entry point; input and drop both feed it.

## Optional AI contract

- Default state: `enabled = false`, endpoint `https://api.openai.com/v1/images/edits`, model `gpt-image-1`, prompt in `web` default state, no key. The AI controls only show when the section is configured; the editor shows a link to Settings otherwise.
- Saving enabled settings requires non-empty endpoint, model and key; endpoint must be `https://…` or an `http://localhost|127.0.0.1|[::1]…` address. This is a local convenience, not a security boundary.
- Clicking **用 AI 再画一张** sets `editor.busy = true`. Only then does `daytoon_ai_request()` return a JSON payload: `{ endpoint, model, prompt, api_key, image }` where `image` is the main photo data URL. Title, body, mood and other photos are never included.
- JS turns the main image into a square 1024×1024 PNG, POSTs multipart `model`, `image`, `prompt`, `n=1`, `size=1024x1024` with `Authorization: Bearer <key>` directly to the configured endpoint. It does not follow arbitrary returned URLs and accepts only `data[0].b64_json`.
- The returned image is decoded via canvas, scaled to ≤768 and stored as a WebP data URL in `editor.cover` with `cover_source = "ai"`. The former cover is kept if the request is cancelled, times out (90 s) or fails. Errors map to human-readable Chinese messages: 401/403 key, 429 busy, timeout, network/CORS, 400/404/422 model/URL, 5xx service, malformed response.
- JS keeps the in-flight controller; closing the editor, discarding, saving or cancelling aborts it and ignores late responses. The API key is never logged, placed in a URL, shown in toasts or included in a backup.

The mock server in `tests/e2e.mjs` verifies the actual multipart field names, Authorization header pattern, model, prompt presence, and that title/body do not appear in the request.

## Deliberate trade-offs

- **MoonBit-rendered HTML, not a JS framework.** This keeps domain, text and UI templates in MoonBit and avoids a bundler; the cost is innerHTML re-renders and manual focus restoration. For a local single-user diary that trade buys a much simpler dependency-free build.
- **One IndexedDB JSON snapshot, not media blobs.** Data URLs keep export/import and backups simple and atomic. IndexedDB quota comfortably covers personal use; large libraries are not a v1 goal.
- **Offline sticker wardrobe rather than fake local AI.** Eight original numbered illustrations replicate the visual promise without claiming recognition. Real photo→cartoon requires the user's own opted-in Images Edits provider.
- **Weekly pages via ribbons.** Every week row exposes a button; an existing weekly page is a button in that ribbon. A weekly page lives on its Monday, so it does not collide with the daily page anchored on the same Monday and appears in month stats by its anchor date.
- **No accounts, sync, reminders or social layer.** The core is static, private and portable.

## Verification

```sh
npm run check       # MoonBit check for the JS target with warnings treated as errors
npm test            # 16 core domain tests + 2 app state-machine tests, in MoonBit
npm run build       # release JS to web/vendor/daytoon.js (ignored by git)
npm run test:e2e    # 3 real-Chrome scenarios against local server + mocked Images Edits
```

E2E uses fixed clock `2026-12-26T12:00:00+08:00` in Asia/Shanghai, covers: daily create/edit/dirty guard/delete confirmation, weekly create/edit, photo upload (including a valid >10 MB PNG), offline stick + AI success (multipart/secret privacy), search keyboard flow, clear-all persistence, invalid import rejection, backup restore with photo and AI cover, reload durability. Every commit footer records the checks actually run for that milestone and references [the roadmap issue](https://github.com/Verabelle/Daytoon/issues/1).
