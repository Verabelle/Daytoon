///|
fn reset_ephemeral_ui() -> Unit {
  app_state.editor = None
  app_state.settings_open = false
  app_state.settings_error = ""
  app_state.settings_draft = app_state.ai
  app_state.confirm = ""
  app_state.confirm_id = ""
  app_state.search_open = false
  app_state.search_query = ""
  app_state.search_active = 0
}

///|
fn select_date(date : String) -> Unit {
  app_state.selected_date = date
  match @core.parse_ymd(date) {
    Some(parts) => {
      app_state.year = parts.year
      app_state.month = parts.month
    }
    None => ()
  }
}

///|
fn has_demo_entries() -> Bool {
  for entry in app_state.entries {
    if entry.is_demo {
      return true
    }
  }
  false
}

///|
fn real_entries() -> Array[@core.Entry] {
  let out : Array[@core.Entry] = []
  for entry in app_state.entries {
    if !entry.is_demo {
      out.push(entry)
    }
  }
  out
}

///|
fn decode_saved_state(raw : String) -> SavedState? {
  if raw.trim() == "" {
    return None
  }
  try {
    let saved : SavedState = @json.from_json(@json.parse(raw))
    if saved.version == 1 {
      Some(saved)
    } else {
      None
    }
  } catch {
    _ => None
  }
}

///|
#export_name("daytoon_boot")
pub fn daytoon_boot(saved_json : String, today : String) -> String {
  let day = match @core.parse_ymd(today) {
    Some(parts) => parts
    None => @core.DateParts::{ year: 2026, month: 1, day: 1, }
  }
  app_state.today = @core.format_ymd(day)
  app_state.year = day.year
  app_state.month = day.month
  app_state.selected_date = @core.format_ymd(day)
  app_state.flash = ""
  reset_ephemeral_ui()
  if saved_json.trim() == "" {
    app_state.entries = demo_entries(app_state.today)
    app_state.ai = default_ai_config()
  } else {
    match decode_saved_state(saved_json) {
      Some(saved) => {
        app_state.entries = saved.entries
        app_state.ai = saved.ai
      }
      None => {
        app_state.entries = demo_entries(app_state.today)
        app_state.ai = default_ai_config()
        app_state.flash = "本地手帐没有读出来，先为你翻开了一本示例。"
      }
    }
  }
  render_app()
}

///|
#export_name("daytoon_snapshot")
pub fn daytoon_snapshot() -> String {
  let saved : SavedState = {
    version: 1,
    entries: app_state.entries,
    ai: app_state.ai,
  }
  @json.ToJson::to_json(saved).stringify()
}

///|
#export_name("daytoon_export_json")
pub fn daytoon_export_json() -> String {
  @core.encode_snapshot(real_entries())
}

///|
#export_name("daytoon_sync_editor")
pub fn daytoon_sync_editor(raw : String) -> Unit {
  match app_state.editor {
    Some(editor) =>
      try {
        let form : EditorForm = @json.from_json(@json.parse(raw))
        if form.title != editor.title || form.body != editor.body {
          editor.error = ""
        }
        editor.title = form.title
        editor.body = form.body
      } catch {
        _ => ()
      }
    None => ()
  }
}

///|
#export_name("daytoon_sync_settings")
pub fn daytoon_sync_settings(raw : String) -> Unit {
  if app_state.settings_open {
    try {
      let form : SettingsForm = @json.from_json(@json.parse(raw))
      app_state.settings_draft = {
        enabled: form.enabled,
        endpoint: form.endpoint,
        model: form.model,
        api_key: form.api_key,
        prompt: form.prompt,
      }
      app_state.settings_error = ""
    } catch {
      _ => ()
    }
  }
}

///|
fn new_editor(kind : String, date : String) -> EditorState {
  let photos : Array[@core.Photo] = []
  {
    original_id: "",
    date: if kind == "weekly" {
      @core.week_start(date)
    } else {
      date
    },
    kind,
    title: "",
    body: "",
    mood: "",
    motif: if kind == "weekly" {
      "book"
    } else {
      "milktea"
    },
    photos,
    cover: "",
    cover_source: "",
    created_at: "",
    seed: 0,
    busy: false,
    ai_error: "",
    error: "",
  }
}

///|
fn editor_from_entry(entry : @core.Entry) -> EditorState {
  {
    original_id: entry.id,
    date: entry.date,
    kind: entry.kind,
    title: entry.title,
    body: entry.body,
    mood: entry.mood,
    motif: entry.motif,
    photos: entry.photos,
    cover: entry.cover,
    cover_source: entry.cover_source,
    created_at: entry.created_at,
    seed: 0,
    busy: false,
    ai_error: "",
    error: "",
  }
}

///|
fn open_daily(date : String) -> Unit {
  match @core.find_entry(app_state.entries, date, "daily") {
    Some(entry) => app_state.editor = Some(editor_from_entry(entry))
    None => app_state.editor = Some(new_editor("daily", date))
  }
}

///|
fn open_weekly(date : String) -> Unit {
  let monday = @core.week_start(date)
  match @core.find_entry(app_state.entries, monday, "weekly") {
    Some(entry) => app_state.editor = Some(editor_from_entry(entry))
    None => app_state.editor = Some(new_editor("weekly", monday))
  }
}

///|
fn editor_is_dirty() -> Bool {
  match app_state.editor {
    Some(editor) =>
      if editor.original_id == "" {
        editor.title != "" ||
        editor.body != "" ||
        editor.photos.length() > 0 ||
        editor.cover != "" ||
        editor.mood != ""
      } else {
        match @core.find_entry_by_id(app_state.entries, editor.original_id) {
          Some(original) =>
            editor.title != original.title ||
            editor.body != original.body ||
            editor.mood != original.mood ||
            editor.motif != original.motif ||
            editor.cover != original.cover ||
            editor.photos != original.photos
          None => true
        }
      }
    None => false
  }
}

///|
fn save_editor(now : String) -> Unit {
  guard app_state.editor is Some(editor) else { return }
  guard @core.parse_ymd(editor.date) is Some(_) else {
    editor.error = "请选择一个有效的日期。"
    return
  }
  let stamp = if now.trim() == "" {
    app_state.today + "T12:00:00.000Z"
  } else {
    now
  }
  let original = if editor.original_id == "" {
    None
  } else {
    @core.find_entry_by_id(app_state.entries, editor.original_id)
  }
  let anchor = if editor.kind == "weekly" {
    @core.week_start(editor.date)
  } else {
    editor.date
  }
  let created_at = match original {
    Some(entry) => entry.created_at
    None => stamp
  }
  let updated_at = match original {
    Some(entry) =>
      if stamp > entry.updated_at {
        stamp
      } else {
        entry.updated_at + "1"
      }
    None => stamp
  }
  let candidate : @core.Entry = {
    id: @core.entry_id(editor.kind, anchor),
    date: anchor,
    kind: editor.kind,
    title: editor.title.trim().to_owned(),
    body: editor.body.trim().to_owned(),
    mood: editor.mood,
    motif: editor.motif,
    photos: editor.photos,
    cover: editor.cover,
    cover_source: if editor.cover == "" {
      ""
    } else {
      editor.cover_source
    },
    created_at,
    updated_at,
    is_demo: false,
  }
  let message = @core.validate_entry(candidate)
  if message != "" {
    editor.error = message
    return
  }
  app_state.entries = @core.upsert_entry(app_state.entries, candidate)
  select_date(anchor)
  app_state.editor = None
  app_state.confirm = ""
  app_state.confirm_id = ""
  app_state.flash = if editor.kind == "weekly" {
    "周记已收进日历。"
  } else {
    "手帐已贴进日历。"
  }
}

///|
fn validate_endpoint(endpoint : String) -> Bool {
  let value = endpoint.trim()
  if value.has_prefix("https://") {
    value.length() > 8
  } else if value.has_prefix("http://localhost") ||
    value.has_prefix("http://127.0.0.1") ||
    value.has_prefix("http://[::1]") {
    value.length() > 10
  } else {
    false
  }
}

///|
fn save_settings() -> Unit {
  let draft = app_state.settings_draft
  if draft.enabled {
    if draft.endpoint.trim() == "" ||
      draft.model.trim() == "" ||
      draft.api_key.trim() == "" {
      app_state.settings_error = "启用 AI 前，请填写 API 地址、模型和密钥。"
      return
    }
    if !validate_endpoint(draft.endpoint) {
      app_state.settings_error = "请填写有效的 API 地址。远程地址需使用 https。"
      return
    }
  }
  app_state.ai = {
    enabled: draft.enabled,
    endpoint: draft.endpoint.trim().to_owned(),
    model: draft.model.trim().to_owned(),
    api_key: draft.api_key.trim().to_owned(),
    prompt: if draft.prompt.trim() == "" {
      default_ai_config().prompt
    } else {
      draft.prompt.trim().to_owned()
    },
  }
  app_state.settings_open = false
  app_state.settings_error = ""
  app_state.flash = "设置已保存。"
}

///|
fn merge_import(raw : String) -> String {
  match @core.decode_snapshot(raw) {
    None =>
      "这不是有效的 Daytoon 备份，请选择正确的 JSON 文件。"
    Some(imported_entries) => {
      let mut added = 0
      let mut updated = 0
      let mut kept = 0
      let mut merged = app_state.entries.copy()
      for imported in imported_entries {
        let incoming = { ..imported, is_demo: false, }
        match @core.find_entry(merged, incoming.date, incoming.kind) {
          None => {
            merged = @core.upsert_entry(merged, incoming)
            added += 1
          }
          Some(existing) =>
            if incoming.updated_at > existing.updated_at {
              merged = @core.upsert_entry(merged, incoming)
              updated += 1
            } else {
              kept += 1
            }
        }
      }
      app_state.entries = merged
      let summary = "备份已导入：新增 \{added} 篇，更新 \{updated} 篇，保留本机 \{kept} 篇。"
      if imported_entries.length() == 0 || (added == 0 && updated == 0) {
        app_state.flash = "已读取备份；本机手帐已是最新。"
      } else {
        app_state.flash = summary
      }
      ""
    }
  }
}

///|
fn load_demo_if_missing() -> Int32 {
  let mut added = 0
  for demo in demo_entries(app_state.today) {
    match @core.find_entry(app_state.entries, demo.date, demo.kind) {
      None => {
        app_state.entries.push(demo)
        added += 1
      }
      Some(_) => ()
    }
  }
  added
}

///|
fn confirm_yes() -> Unit {
  match app_state.confirm {
    "discard" => app_state.editor = None
    "delete-entry" => {
      let weekly = match
        @core.find_entry_by_id(app_state.entries, app_state.confirm_id) {
        Some(entry) => entry.kind == "weekly"
        None => false
      }
      app_state.entries = @core.delete_entry(
        app_state.entries,
        app_state.confirm_id,
      )
      app_state.flash = if weekly {
        "周记已删除。"
      } else {
        "手帐已删除。"
      }
    }
    "clear-demo" => {
      let remaining : Array[@core.Entry] = []
      for entry in app_state.entries {
        if !entry.is_demo {
          remaining.push(entry)
        }
      }
      app_state.entries = remaining
      app_state.flash = "示例已收起，现在这本手帐只属于你。"
    }
    "clear-all" => {
      app_state.entries = []
      app_state.flash = "手帐本已经清空。"
    }
    _ => ()
  }
  app_state.confirm = ""
  app_state.confirm_id = ""
}

///|
fn dispatch_action(action : String, payload : String, now : String) -> String {
  app_state.flash = ""
  match action {
    "select-day" => if @core.is_valid_ymd(payload) { select_date(payload) }
    "prev-month" => {
      let (next_year, next_month) = @core.shift_month(
        app_state.year,
        app_state.month,
        -1,
      )
      app_state.year = next_year
      app_state.month = next_month
      set_month_selection()
    }
    "next-month" => {
      let (next_year, next_month) = @core.shift_month(
        app_state.year,
        app_state.month,
        1,
      )
      app_state.year = next_year
      app_state.month = next_month
      set_month_selection()
    }
    "go-today" =>
      match @core.parse_ymd(app_state.today) {
        Some(parts) => {
          app_state.year = parts.year
          app_state.month = parts.month
          app_state.selected_date = app_state.today
        }
        None => ()
      }
    "new-daily" => {
      let date = if @core.is_valid_ymd(payload) {
        payload
      } else {
        app_state.selected_date
      }
      open_daily(date)
      app_state.confirm = ""
    }
    "new-weekly" => {
      let date = if @core.is_valid_ymd(payload) {
        payload
      } else {
        app_state.selected_date
      }
      open_weekly(date)
      app_state.confirm = ""
    }
    "edit-entry" => {
      match @core.find_entry_by_id(app_state.entries, payload) {
        Some(entry) => app_state.editor = Some(editor_from_entry(entry))
        None => ()
      }
      app_state.confirm = ""
    }
    "editor-mood" =>
      match app_state.editor {
        Some(editor) => {
          editor.mood = if editor.mood == payload { "" } else { payload }
          editor.error = ""
        }
        None => ()
      }
    "editor-motif" =>
      match app_state.editor {
        Some(editor) => {
          editor.motif = payload
          editor.error = ""
          editor.ai_error = ""
          refresh_local_cover(editor)
        }
        None => ()
      }
    "generate-local" =>
      match app_state.editor {
        Some(editor) => {
          editor.seed += 1
          editor.error = ""
          editor.ai_error = ""
          refresh_local_cover(editor)
        }
        None => ()
      }
    "generate-ai" =>
      match app_state.editor {
        Some(editor) => {
          editor.error = ""
          editor.ai_error = ""
          if editor.photos.length() == 0 {
            editor.ai_error = "先加一张今天的照片，再让 AI 来画。"
          } else if !app_state.ai.enabled ||
            app_state.ai.api_key.trim() == "" ||
            app_state.ai.endpoint.trim() == "" ||
            app_state.ai.model.trim() == "" {
            editor.ai_error = "还没有配置好 AI，请先到设置里启用并填写密钥。"
          } else {
            editor.busy = true
          }
        }
        None => ()
      }
    "cancel-ai" =>
      match app_state.editor {
        Some(editor) => {
          editor.busy = false
          editor.ai_error = ""
        }
        None => ()
      }
    "ai-success" =>
      match app_state.editor {
        Some(editor) =>
          if editor.busy {
            editor.cover = payload
            editor.cover_source = "ai"
            editor.busy = false
            editor.ai_error = ""
            app_state.flash = "AI 漫画已贴进封面，记得保存手帐。"
          }
        None => ()
      }
    "ai-error" =>
      match app_state.editor {
        Some(editor) => {
          editor.busy = false
          editor.ai_error = payload
        }
        None => ()
      }
    "remove-photo" => remove_photo(payload)
    "make-main" => make_main_photo(payload)
    "photo-error" =>
      match app_state.editor {
        Some(editor) => editor.error = payload
        None => app_state.flash = payload
      }
    "close-editor" =>
      if editor_is_dirty() {
        app_state.confirm = "discard"
      } else {
        app_state.editor = None
      }
    "confirm-yes" => confirm_yes()
    "confirm-no" => {
      app_state.confirm = ""
      app_state.confirm_id = ""
    }
    "delete-entry" => {
      app_state.confirm = "delete-entry"
      app_state.confirm_id = payload
    }
    "clear-demo" => app_state.confirm = "clear-demo"
    "clear-all" => app_state.confirm = "clear-all"
    "load-demo" => {
      let added = load_demo_if_missing()
      app_state.flash = if added > 0 {
        "示例手帐已经摊开，随便逛逛吧。"
      } else {
        "示例手帐已经在这里了。"
      }
    }
    "open-search" =>
      if app_state.editor is None &&
        !app_state.settings_open &&
        app_state.confirm == "" {
        app_state.search_open = true
        app_state.search_query = ""
        app_state.search_active = 0
      }
    "close-search" => {
      app_state.search_open = false
      app_state.search_query = ""
      app_state.search_active = 0
    }
    "search-set" => {
      app_state.search_query = payload
      app_state.search_active = 0
    }
    "search-move" => {
      let results = @core.search_entries(
        app_state.entries,
        app_state.search_query,
      )
      let count = results.length()
      if count > 0 {
        let next = if payload == "up" {
          app_state.search_active - 1
        } else {
          app_state.search_active + 1
        }
        app_state.search_active = if next < 0 {
          count - 1
        } else if next >= count {
          0
        } else {
          next
        }
      } else {
        app_state.search_active = 0
      }
    }
    "search-clear" => {
      app_state.search_query = ""
      app_state.search_active = 0
    }
    "search-select" =>
      match @core.find_entry_by_id(app_state.entries, payload) {
        Some(entry) => {
          select_date(entry.date)
          app_state.search_open = false
          app_state.search_query = ""
          app_state.search_active = 0
        }
        None => ()
      }
    "save-editor" => save_editor(now)
    "open-settings" => {
      app_state.settings_draft = app_state.ai
      app_state.settings_error = ""
      app_state.settings_open = true
    }
    "close-settings" => {
      app_state.settings_open = false
      app_state.settings_error = ""
    }
    "save-settings" => save_settings()
    "clear-ai-key" => {
      app_state.settings_draft.api_key = ""
      app_state.settings_draft.enabled = false
      app_state.ai.api_key = ""
      app_state.ai.enabled = false
      app_state.settings_error = ""
      app_state.flash = "密钥已清除。"
    }
    "export-ok" => app_state.flash = "备份已下载。"
    "export-empty" => app_state.flash = "还没有可以备份的手帐。"
    "import-backup" => {
      let error = merge_import(payload)
      if error != "" {
        app_state.settings_error = error
      }
    }
    "storage-error" =>
      app_state.flash = "设置没保存上，请再试一次。"
    _ => ()
  }
  render_app()
}

///|
fn set_month_selection() -> Unit {
  match @core.parse_ymd(app_state.today) {
    Some(parts) =>
      if parts.year == app_state.year && parts.month == app_state.month {
        app_state.selected_date = app_state.today
      } else {
        app_state.selected_date = @core.format_ymd(@core.DateParts::{
          year: app_state.year,
          month: app_state.month,
          day: 1,
        })
      }
    None => ()
  }
}

///|
#export_name("daytoon_dispatch")
pub fn daytoon_dispatch(
  action : String,
  payload : String,
  now : String,
) -> String {
  dispatch_action(action, payload, now)
}

///|
#export_name("daytoon_ai_request")
pub fn daytoon_ai_request() -> String {
  build_ai_request()
}
