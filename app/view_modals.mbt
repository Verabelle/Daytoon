///|
fn editor_has_content(editor : EditorState) -> Bool {
  editor.title.trim() != "" ||
  editor.body.trim() != "" ||
  editor.photos.length() > 0
}

///|
fn render_editor_media(editor : EditorState) -> String {
  let b = StringBuilder(capacity=2500)
  if editor.cover != "" {
    b.write_string("<div class='cover-preview-tape' aria-hidden='true'></div>")
    b.write_string("<div class='cover-preview-frame has-cover'>")
    b.write_string(
      "<img src='\{escape_html(editor.cover)}' alt='当前封面预览'>",
    )
    b.write_string("</div>")
    b.write_string(
      "<p class='cover-preview-caption'><span aria-hidden='true'>✎</span> ",
    )
    b.write_string(
      if editor.cover_source == "ai" {
        "AI 漫画封面"
      } else if editor.cover_source == "local" {
        "离线手绘贴纸"
      } else {
        "当前封面"
      },
    )
    b.write_string("</p>")
  } else {
    b.write_string("<div class='cover-preview-frame is-empty'>")
    b.write_string(
      "<span class='cover-empty-spark' aria-hidden='true'>✦</span>",
    )
    b.write_string(
      "<span class='cover-empty-scribble' aria-hidden='true'>⌁</span>",
    )
    b.write_string(
      "<p class='cover-empty-title'>先写下来，<br>封面可以稍后再画。</p>",
    )
    b.write_string(
      "<span class='cover-empty-doodle' aria-hidden='true'>✎</span>",
    )
    b.write_string("</div>")
    b.write_string(
      "<p class='cover-preview-caption'>文字本身，也是一张很好的封面。</p>",
    )
  }
  b.to_string()
}

///|
fn editor_kind_title(editor : EditorState) -> String {
  let weekly = editor.kind == "weekly"
  let editing = editor.original_id != ""
  if editing {
    if weekly {
      "编辑周记"
    } else {
      "编辑日记"
    }
  } else if weekly {
    "写本周小结"
  } else if editor.date == app_state.today {
    "写今天的日记"
  } else {
    "写这一天的日记"
  }
}

///|
fn editor_context(editor : EditorState) -> String {
  if editor.kind == "weekly" {
    @core.range_label(
      @core.week_start(editor.date),
      @core.week_end(editor.date),
    ) +
    " · 本周小结"
  } else {
    @core.cn_date(editor.date) + " · " + @core.weekday_label(editor.date)
  }
}

///|
fn render_editor(editor : EditorState) -> String {
  let b = StringBuilder(capacity=16_000)
  let weekly = editor.kind == "weekly"
  let title_text = editor_kind_title(editor)
  let save_label = if weekly { "保存周记" } else { "保存手帐" }
  let title_placeholder = if weekly {
    "给这一周起个名字（可不填）"
  } else {
    "给今天起个名字（可不填）"
  }
  let body_placeholder = if weekly {
    "这一周，最想记住的是什么？写几句给未来的自己…"
  } else {
    "今天发生了什么？把当时的画面、声音和心情写下来…"
  }
  b.write_string("<div class='modal-layer editor-layer' data-overlay='editor'>")
  b.write_string(
    "<div class='modal-backdrop' data-action='close-editor' aria-hidden='true'></div>",
  )
  b.write_string(
    "<section class='modal-card editor-modal' role='dialog' aria-modal='true' aria-labelledby='editor-heading' tabindex='-1'>",
  )
  b.write_string("<header class='modal-head'>")
  b.write_string("<div><p class='modal-kicker'>")
  b.write_string(
    if weekly {
      "A PAGE FOR THE WEEK"
    } else {
      "A PAGE FOR TODAY"
    },
  )
  b.write_string("</p><h2 id='editor-heading'>\{escape_html(title_text)}</h2>")
  b.write_string(
    "<p class='editor-context'>\{editor_context(editor)}</p></div>",
  )
  b.write_string(
    "<button type='button' class='modal-close' data-action='close-editor' data-focus='editor-close' aria-label='关闭编辑器'><span aria-hidden='true'>×</span></button>",
  )
  b.write_string("</header>")
  b.write_string("<form class='editor-form' data-form='editor' novalidate>")
  b.write_string("<div class='editor-media'>")
  b.write_string(render_editor_media(editor))
  b.write_string("<p class='editor-kind-note'><span aria-hidden='true'>}")
  b.write_string(if weekly { "周记" } else { "日常" })
  b.write_string("</span> · 把这一页留给自己的日历。</p>")
  b.write_string("</div>")
  b.write_string("<div class='editor-fields'>")
  b.write_string(
    "<div class='field'><div class='field-label-row'><label class='field-label' for='editor-title'>标题 <span class='optional'>选填</span></label></div>",
  )
  b.write_string(
    "<input class='input' id='editor-title' name='title' type='text' maxlength='60' autocomplete='off' placeholder='\{title_placeholder}' value='\{escape_html(editor.title)}' data-field='title' data-focus='editor-title' data-autofocus='true'>",
  )
  b.write_string("</div>")
  b.write_string(
    "<div class='field'><span class='field-label' id='mood-label'>",
  )
  b.write_string(if weekly { "这一周的心情" } else { "今天的心情" })
  b.write_string(
    " <span class='optional'>选填</span></span><div class='mood-row' role='group' aria-labelledby='mood-label'>",
  )
  for key in @core.mood_keys() {
    let pressed = if editor.mood == key { "true" } else { "false" }
    b.write_string(
      "<button type='button' class='mood-chip' data-action='editor-mood' data-value='\{key}' data-focus='editor-mood-\{key}' aria-pressed='\{pressed}'>\{@core.mood_emoji(key)} \{@core.mood_label(key)}</button>",
    )
  }
  b.write_string("</div></div>")
  b.write_string(
    "<div class='field'><div class='field-label-row'><label class='field-label' for='editor-body'>正文</label>",
  )
  b.write_string(
    "<span class='char-count' id='body-count'>\{editor.body.char_length()} / 5000</span></div>",
  )
  b.write_string(
    "<textarea class='textarea' id='editor-body' name='body' rows='8' maxlength='5000' placeholder='\{body_placeholder}' data-field='body' data-focus='editor-body'>\{escape_html(editor.body)}</textarea>",
  )
  b.write_string("</div>")
  if editor.ai_error != "" {
    b.write_string(
      "<p class='form-error' role='alert'>\{escape_html(editor.ai_error)}</p>",
    )
  }
  if editor.error != "" {
    b.write_string(
      "<p class='form-error' role='alert'>\{escape_html(editor.error)}</p>",
    )
  }
  b.write_string(
    "<footer class='editor-foot'><p class='editor-helper'>写点什么，或加一张照片吧。</p><div class='editor-foot-actions'>",
  )
  b.write_string(
    "<button type='button' class='btn btn-ghost' data-action='close-editor' data-focus='editor-cancel'>取消</button>",
  )
  let disabled = if editor_has_content(editor) { "" } else { " disabled" }
  b.write_string(
    "<button type='submit' class='btn btn-primary' id='save-entry' data-save-entry='true' data-focus='editor-save'\{disabled}>\{save_label}</button>",
  )
  b.write_string("</div></footer>")
  b.write_string("</div></form></section></div>")
  b.to_string()
}

///|
fn render_settings() -> String {
  ""
}

///|
fn render_search() -> String {
  ""
}

///|
fn confirm_copy() -> (String, String, String, String) {
  match app_state.confirm {
    "discard" => {
      let weekly = match app_state.editor {
        Some(editor) => editor.kind == "weekly"
        None => false
      }
      (
        if weekly {
          "要放下这篇周记吗？"
        } else {
          "要放下这篇手帐吗？"
        },
        "还没保存的内容会消失。",
        "继续写",
        "放弃修改",
      )
    }
    "delete-entry" => {
      let weekly = match
        @core.find_entry_by_id(app_state.entries, app_state.confirm_id) {
        Some(entry) => entry.kind == "weekly"
        None => false
      }
      (
        if weekly {
          "删掉这篇周记？"
        } else {
          "删掉这篇手帐？"
        },
        "它会从日历上消失，而且无法找回。",
        "留着",
        "删除",
      )
    }
    "clear-demo" =>
      (
        "清空示例手帐？", "示例会从日历上消失，你自己写下的手帐会留下。",
        "留着示例", "清空示例",
      )
    "clear-all" =>
      (
        "清空整本手帐？", "所有日记、照片和封面都会从这台设备上删除，无法找回。",
        "先留着", "全部清空",
      )
    _ => ("确定要继续吗？", "", "取消", "确定")
  }
}

///|
fn render_confirm() -> String {
  let (title, body, cancel_label, confirm_label) = confirm_copy()
  let b = StringBuilder(capacity=3000)
  b.write_string(
    "<div class='modal-layer confirm-layer' data-overlay='confirm'>",
  )
  b.write_string(
    "<div class='modal-backdrop' data-action='confirm-no' aria-hidden='true'></div>",
  )
  b.write_string(
    "<section class='modal-card confirm-card' role='alertdialog' aria-modal='true' aria-labelledby='confirm-title' aria-describedby='confirm-body'>",
  )
  b.write_string("<span class='confirm-mark' aria-hidden='true'>?</span>")
  b.write_string("<h2 id='confirm-title'>\{escape_html(title)}</h2>")
  b.write_string("<p id='confirm-body'>\{escape_html(body)}</p>")
  b.write_string("<div class='confirm-actions'>")
  b.write_string(
    "<button type='button' class='btn btn-ghost' data-action='confirm-no' data-autofocus='true'>\{escape_html(cancel_label)}</button>",
  )
  b.write_string(
    "<button type='button' class='btn btn-danger' data-action='confirm-yes'>\{escape_html(confirm_label)}</button>",
  )
  b.write_string("</div></section></div>")
  b.to_string()
}
