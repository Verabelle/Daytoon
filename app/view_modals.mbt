///|
fn editor_has_content(editor : EditorState) -> Bool {
  editor.title.trim() != "" ||
  editor.body.trim() != "" ||
  editor.photos.length() > 0
}

///|
fn render_editor_media(editor : EditorState) -> String {
  let b = StringBuilder(capacity=8000)
  b.write_string("<div class='cover-studio'>")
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
        "离线贴纸 · " + motif_label(editor.motif)
      } else if editor.cover_source == "sample" {
        "示例封面"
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
    if editor.photos.length() > 0 {
      b.write_string(
        "<p class='cover-empty-title'>还差一张封面。<br>点下面的主题，贴一张手绘贴纸。</p>",
      )
    } else {
      b.write_string(
        "<p class='cover-empty-title'>给这一天<br>配一张手绘贴纸吧。</p>",
      )
    }
    b.write_string(
      "<span class='cover-empty-doodle' aria-hidden='true'>✎</span>",
    )
    b.write_string("</div>")
    b.write_string(
      "<p class='cover-preview-caption'>挑一个主题，再给它添一张今天的照片。</p>",
    )
  }
  b.write_string(
    "<div class='motif-picker'><span class='motif-label'>贴纸主题</span><div class='motif-chips' role='group' aria-label='选择离线贴纸主题'>",
  )
  for option in motif_options() {
    let (key, emoji, label) = option
    let pressed = if editor.motif == key { "true" } else { "false" }
    b.write_string(
      "<button type='button' class='motif-chip' data-action='editor-motif' data-value='\{key}' data-focus='editor-motif-\{key}' aria-pressed='\{pressed}' title='离线贴纸：\{label}'><span aria-hidden='true'>\{emoji}</span> \{label}</button>",
    )
  }
  b.write_string("</div></div>")
  b.write_string(render_editor_ai_controls(editor))
  b.write_string("</div>")
  b.write_string(
    "<div class='photo-tray'><div class='photo-tray-head'><span class='field-label'>照片 <span class='photo-count'>\{editor.photos.length()}/6</span></span>",
  )
  if editor.photos.length() > 0 {
    b.write_string(
      "<span class='photo-tip'>第一张是主图，用来配封面</span>",
    )
  }
  b.write_string("</div>")
  if editor.photos.length() > 0 {
    b.write_string("<div class='photo-grid'>")
    for i in 0..<editor.photos.length() {
      let photo = editor.photos[i]
      b.write_string(
        "<figure class='photo-tile' data-photo-tile='true' data-photo-index='\{i}'>",
      )
      b.write_string(
        "<img src='\{escape_html(photo.url)}' alt='\{escape_html(photo.name)}'>",
      )
      if i == 0 {
        b.write_string("<figcaption class='main-badge'>主图</figcaption>")
      } else {
        b.write_string(
          "<button type='button' class='photo-promote' data-action='make-main' data-value='\{i}' aria-label='把\{escape_html(photo.name)}设为主图'>设为主图</button>",
        )
      }
      b.write_string(
        "<button type='button' class='photo-remove' data-action='remove-photo' data-value='\{i}' aria-label='移除照片：\{escape_html(photo.name)}'><span aria-hidden='true'>×</span></button></figure>",
      )
    }
    b.write_string("</div>")
  }
  b.write_string(
    "<label class='dropzone' for='photo-files' data-dropzone='true'>",
  )
  b.write_string(
    "<input id='photo-files' class='sr-only' type='file' accept='image/jpeg,image/png,image/webp' multiple data-photo-input='true'>",
  )
  b.write_string(
    "<span class='dropzone-icon' aria-hidden='true'>＋</span><span class='dropzone-copy'><strong>拖入照片，或点击选择</strong><small>支持 JPG、PNG、WebP，单张不超过 200 MB，保存时会自动压缩。</small></span></label>",
  )
  b.write_string("</div>")
  b.to_string()
}

///|
fn ai_configured() -> Bool {
  let ai = app_state.ai
  ai.enabled &&
  ai.endpoint.trim() != "" &&
  ai.model.trim() != "" &&
  ai.api_key.trim() != ""
}

///|
fn render_editor_ai_controls(editor : EditorState) -> String {
  let b = StringBuilder(capacity=3000)
  b.write_string(
    "<div class='ai-studio'><div class='ai-heading'><span class='ai-name'><span aria-hidden='true'>✦</span> AI 漫画</span>",
  )
  if editor.busy {
    b.write_string("<span class='ai-state is-working'>正在画</span>")
  } else if ai_configured() {
    b.write_string("<span class='ai-state is-ready'>已开启</span>")
  } else {
    b.write_string("<span class='ai-state'>可选</span>")
  }
  b.write_string("</div>")
  if editor.busy {
    b.write_string(
      "<div class='ai-busy' role='status'><span class='ai-wand' aria-hidden='true'>✦</span><span>AI 正在把主图变成一张小漫画，请稍等…</span></div>" +
      "<button type='button' class='btn btn-ghost btn-ai' data-action='cancel-ai' data-focus='cancel-ai'>停止 AI 作画</button>",
    )
  } else if !ai_configured() {
    b.write_string(
      "<p class='ai-note'>默认使用免费的离线贴纸。想让 AI 来画？先在设置里接入一个支持 Images Edits 的服务。</p>" +
      "<button type='button' class='ai-settings-link' data-action='open-settings' data-focus='open-ai-settings'><span aria-hidden='true'>✦</span> 去设置 AI 漫画</button>",
    )
  } else {
    let disabled = if editor.photos.length() == 0 { " disabled" } else { "" }
    b.write_string(
      "<button type='button' class='btn btn-ai' data-action='generate-ai' data-focus='editor-generate-ai'\{disabled}><span aria-hidden='true'>✦</span> 用 AI 再画一张</button>" +
      "<p class='ai-note'>会用主图在你的 API 地址生成 1 张图，可能产生费用。</p>",
    )
  }
  if editor.ai_error != "" {
    b.write_string(
      "<p class='form-error ai-error' role='alert'>\{escape_html(editor.ai_error)}</p>",
    )
  }
  b.write_string("</div>")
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
  let draft = app_state.settings_draft
  let b = StringBuilder(capacity=15_000)
  b.write_string(
    "<div class='modal-layer settings-layer' data-overlay='settings'>",
  )
  b.write_string(
    "<div class='modal-backdrop' data-action='close-settings' aria-hidden='true'></div>",
  )
  b.write_string(
    "<section class='modal-card settings-modal' role='dialog' aria-modal='true' aria-labelledby='settings-heading' tabindex='-1'>",
  )
  b.write_string(
    "<header class='modal-head'><div><p class='modal-kicker'>YOUR LITTLE STUDIO</p><h2 id='settings-heading'>设置</h2>",
  )
  b.write_string(
    "<p class='settings-sub'>调好画画的工具，然后继续写今天。</p></div>",
  )
  b.write_string(
    "<button type='button' class='modal-close' data-action='close-settings' data-focus='settings-close' aria-label='关闭设置'><span aria-hidden='true'>×</span></button></header>",
  )
  b.write_string("<form class='settings-form' data-form='settings' novalidate>")
  b.write_string("<section class='settings-section'>")
  b.write_string(
    "<div class='settings-section-head'><div><p class='section-kicker'>OPTIONAL · AI COMICS</p><h3>AI 漫画</h3></div>",
  )
  b.write_string(
    if draft.enabled {
      "<span class='settings-state is-on'>已开启</span>"
    } else {
      "<span class='settings-state'>仅离线</span>"
    },
  )
  b.write_string("</div>")
  b.write_string(
    "<p class='settings-intro'>默认使用免费的离线贴纸。想让封面多一种手绘感，可以接入兼容 OpenAI Images Edits 的服务。</p>",
  )
  let checked = if draft.enabled { " checked" } else { "" }
  b.write_string(
    "<label class='switch-row' for='ai-enabled'><input class='switch-input' id='ai-enabled' name='enabled' type='checkbox'\{checked}><span class='switch-track' aria-hidden='true'><span></span></span><span class='switch-text'>启用 AI 漫画</span></label>",
  )
  b.write_string(
    "<p class='field-helper switch-helper'>关闭时不会发出任何 AI 请求。</p>",
  )
  b.write_string(
    "<div class='field'><label class='field-label' for='ai-endpoint'>API 地址</label>",
  )
  b.write_string(
    "<input class='input settings-input' id='ai-endpoint' name='endpoint' type='url' value='\{escape_html(draft.endpoint)}' placeholder='https://api.openai.com/v1/images/edits' spellcheck='false' autocomplete='off' data-autofocus='true'>",
  )
  b.write_string(
    "<p class='field-helper'>请填写完整的 Images Edits 地址；远程地址需使用 https，且服务要允许浏览器跨域访问。</p></div>",
  )
  b.write_string(
    "<div class='field'><label class='field-label' for='ai-model'>模型</label>",
  )
  b.write_string(
    "<input class='input settings-input' id='ai-model' name='model' type='text' value='\{escape_html(draft.model)}' placeholder='gpt-image-1' spellcheck='false' autocomplete='off'></div>",
  )
  b.write_string(
    "<div class='field'><div class='field-label-row'><label class='field-label' for='ai-key'>API 密钥</label>",
  )
  b.write_string(
    "<button type='button' class='key-reveal' id='key-reveal' aria-pressed='false' aria-controls='ai-key'>显示</button></div>",
  )
  b.write_string(
    "<input class='input settings-input' id='ai-key' name='api_key' type='password' value='\{escape_html(draft.api_key)}' placeholder='sk-…' spellcheck='false' autocomplete='off'>",
  )
  b.write_string(
    "<p class='field-helper'>只保存在这个浏览器里（未加密），生成时直接发送到你填写的 API 地址，不会写入手帐或备份。</p></div>",
  )
  b.write_string(
    "<div class='field'><label class='field-label' for='ai-prompt'>画风提示词</label>",
  )
  b.write_string(
    "<textarea class='textarea prompt-input' id='ai-prompt' name='prompt' rows='3' maxlength='1200'>\{escape_html(draft.prompt)}</textarea>",
  )
  b.write_string(
    "<p class='field-helper'>描述你想要的画风；留空会使用默认提示词。</p></div>",
  )
  b.write_string(
    "<div class='privacy-note'><span aria-hidden='true'>✦</span><p>使用 AI 时，主图会发送到你填写的 API 地址，不会发送正文、标题、心情或其他照片。</p></div>",
  )
  b.write_string("</section>")
  let own_entries = real_entries().length()
  b.write_string("<section class='settings-section settings-data'>")
  b.write_string(
    "<div class='settings-section-head'><div><p class='section-kicker'>YOUR PAPER TRAIL</p><h3>手帐备份</h3></div>",
  )
  b.write_string(
    "<span class='settings-state'>\{own_entries} 篇自己的手帐</span></div>",
  )
  b.write_string(
    "<p class='settings-intro'>这本手帐只住在这台设备里。偶尔给它做一份备份，换浏览器或换电脑时也能带上。</p>",
  )
  b.write_string("<div class='data-actions'>")
  let export_disabled = if own_entries == 0 { " disabled" } else { "" }
  b.write_string(
    "<button type='button' class='btn btn-ghost data-button' data-action='export-backup' data-focus='export-backup'\{export_disabled}>导出全部备份</button>",
  )
  b.write_string(
    "<button type='button' class='btn btn-ghost data-button' id='import-backup-button' data-focus='import-backup'>导入备份文件</button>",
  )
  b.write_string(
    "<input id='backup-file' class='sr-only' type='file' accept='application/json,.json' data-backup-input='true'>",
  )
  b.write_string("</div>")
  b.write_string(
    "<p class='field-helper'>备份里只有你的手帐、照片和封面，不包含示例手帐、AI 设置或 API 密钥。导入时按日期合并，较新的版本会被保留。</p>",
  )
  if own_entries == 0 {
    b.write_string(
      "<p class='field-helper data-empty'>还没有可以备份的手帐。示例手帐不会进入备份。</p>",
    )
  }
  if app_state.entries.length() > 0 {
    b.write_string(
      "<div class='data-danger'><button type='button' class='text-action' data-action='clear-all' data-focus='clear-all'>清空全部手帐</button><span>会删掉这台设备上的所有日记与照片，无法找回。</span></div>",
    )
  }
  b.write_string("</section>")
  if app_state.settings_error != "" {
    b.write_string(
      "<p class='form-error' role='alert'>\{escape_html(app_state.settings_error)}</p>",
    )
  }
  b.write_string("<footer class='settings-foot'>")
  if app_state.ai.api_key != "" {
    b.write_string(
      "<button type='button' class='text-action' data-action='clear-ai-key' data-focus='clear-ai-key'>清除密钥</button>",
    )
  } else {
    b.write_string("<span></span>")
  }
  b.write_string(
    "<div class='settings-actions'><button type='button' class='btn btn-ghost' data-action='close-settings' data-focus='settings-cancel'>取消</button><button type='submit' class='btn btn-primary' data-focus='settings-save'>保存设置</button></div></footer>",
  )
  b.write_string("</form></section></div>")
  b.to_string()
}

///|
fn search_excerpt(entry : @core.Entry) -> String {
  let body = entry.body.trim().to_owned()
  if body != "" {
    body.replace_all(old="\n", new=" ")
  } else if entry.title.trim() != "" {
    "这一页只留下了一个标题。"
  } else {
    "只有一张封面，也很可爱。"
  }
}

///|
fn render_search() -> String {
  let query = app_state.search_query
  let trimmed = query.trim().to_owned()
  let results : Array[@core.Entry] = if trimmed == "" {
    []
  } else {
    @core.search_entries(app_state.entries, query)
  }
  let b = StringBuilder(capacity=20_000)
  b.write_string("<div class='modal-layer search-layer' data-overlay='search'>")
  b.write_string(
    "<div class='modal-backdrop' data-action='close-search' aria-hidden='true'></div>",
  )
  b.write_string(
    "<section class='modal-card search-modal' role='dialog' aria-modal='true' aria-labelledby='search-heading' tabindex='-1'>",
  )
  b.write_string("<h2 id='search-heading' class='sr-only'>搜索手帐</h2>")
  b.write_string("<div class='search-head'><span class='search-leading'>")
  b.write_string(icon_search())
  b.write_string(
    "</span><label class='sr-only' for='search-input'>搜索标题、正文或日期</label>",
  )
  let active_desc = if results.length() > 0 &&
    app_state.search_active >= 0 &&
    app_state.search_active < results.length() {
    " aria-activedescendant='search-option-\{app_state.search_active}'"
  } else {
    ""
  }
  b.write_string(
    "<input class='search-input' id='search-input' name='q' type='search' placeholder='搜索标题、正文或日期…' value='\{escape_html(query)}' maxlength='80' autocomplete='off' spellcheck='false' enterkeyhint='search' aria-controls='search-results' data-focus='search-input' data-autofocus='true'\{active_desc}>",
  )
  if query != "" {
    b.write_string(
      "<button type='button' class='search-clear' data-action='search-clear' data-focus='search-clear' aria-label='清空搜索'>×</button>",
    )
  }
  b.write_string(
    "<button type='button' class='search-close' data-action='close-search' data-focus='search-close' aria-label='关闭搜索'>Esc</button></div>",
  )
  b.write_string("<div class='search-scroll'>")
  if trimmed == "" {
    b.write_string(
      "<div class='search-empty'><span class='search-doodle' aria-hidden='true'>⌕</span><p>输入关键词，翻一翻过去的日子。</p><span>可以搜标题、正文或日期。</span></div>",
    )
  } else if results.length() == 0 {
    b.write_string(
      "<div class='search-empty' role='status'><span class='search-doodle' aria-hidden='true'>✦</span><p class='search-no-result'>没有找到相关手帐。</p><span>换个关键词试试。</span></div>",
    )
  } else {
    b.write_string(
      "<div class='search-results' id='search-results' role='listbox' aria-label='搜索结果'>",
    )
    for i in 0..<results.length() {
      let entry = results[i]
      let selected = i == app_state.search_active
      let weekly = entry.kind == "weekly"
      b.write_string("<button type='button' class='search-result")
      if selected {
        b.write_string(" is-active")
      }
      b.write_string(
        "' id='search-option-\{i}' role='option' aria-selected='\{if selected { "true" } else { "false" }}' data-action='search-select' data-value='\{escape_html(entry.id)}' data-focus='search-result-\{i}'>",
      )
      if entry.cover != "" {
        b.write_string(
          "<img class='search-thumb' src='\{escape_html(entry.cover)}' alt='' width='62' height='62'>",
        )
      } else {
        b.write_string(
          "<span class='search-thumb search-thumb-empty' aria-hidden='true'>✎</span>",
        )
      }
      b.write_string(
        "<span class='search-result-copy'><span class='search-result-meta'><span class='search-kind'>",
      )
      b.write_string(if weekly { "周记" } else { "日手帐" })
      b.write_string("</span><span>")
      b.write_string(
        if weekly {
          @core.range_label(entry.date, @core.week_end(entry.date))
        } else {
          @core.cn_date(entry.date)
        },
      )
      b.write_string(
        "</span></span><span class='search-result-title'>\{escape_html(@core.display_title(entry))}</span>",
      )
      b.write_string(
        "<span class='search-result-excerpt'>\{escape_html(search_excerpt(entry))}</span></span></button>",
      )
    }
    b.write_string("</div>")
  }
  b.write_string(
    "</div><footer class='search-foot'><span class='search-keys'>↑↓ 选择 · Enter 打开 · Esc 关闭</span>",
  )
  b.write_string("<span class='search-count'>")
  if trimmed != "" {
    b.write_string("找到 \{results.length()} 篇手帐")
  } else {
    b.write_string("所有内容只在本机搜索")
  }
  b.write_string("</span></footer></section></div>")
  b.to_string()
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
