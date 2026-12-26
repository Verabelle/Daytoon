///|
fn escape_html(value : String) -> String {
  let a = value.replace_all(old="&", new="&amp;")
  let b = a.replace_all(old="<", new="&lt;")
  let c = b.replace_all(old=">", new="&gt;")
  let d = c.replace_all(old="\"", new="&quot;")
  d.replace_all(old="'", new="&#39;")
}

///|
fn tint_for(motif : String) -> String {
  match motif {
    "milktea" => "#FCE2B6"
    "coffee" => "#F9DFCE"
    "treat" => "#F6D8CE"
    "flowers" => "#E4EDD8"
    "cat" => "#F9E5C2"
    "book" => "#F8DDD3"
    "sunset" => "#FFE8B7"
    "rain" => "#D9E8E2"
    _ => "#F7E7C9"
  }
}

///|
fn icon_search() -> String {
  "<svg class='icon' viewBox='0 0 24 24' fill='none' stroke='currentColor' stroke-width='1.9' stroke-linecap='round' aria-hidden='true'><circle cx='10.7' cy='10.7' r='6.4'/><path d='m15.5 15.5 4.6 4.6'/></svg>"
}

///|
fn icon_settings() -> String {
  "<svg class='icon' viewBox='0 0 24 24' fill='none' stroke='currentColor' stroke-width='1.9' stroke-linecap='round' aria-hidden='true'><path d='M4 7h9M18 7h2M4 17h2M11 17h9'/><circle cx='15.8' cy='7' r='2.2'/><circle cx='8.6' cy='17' r='2.2'/></svg>"
}

///|
fn icon_pen() -> String {
  "<svg class='icon' viewBox='0 0 24 24' fill='none' stroke='currentColor' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round' aria-hidden='true'><path d='m14.5 4.8 4.7 4.7M5 19l1.1-5.2L16.8 3.1a1.3 1.3 0 0 1 1.9 0l2.2 2.2a1.3 1.3 0 0 1 0 1.9L10.2 17.9 5 19Z'/></svg>"
}

///|
fn icon_arrow() -> String {
  "<svg class='icon' viewBox='0 0 24 24' fill='none' stroke='currentColor' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round' aria-hidden='true'><path d='M5 12h14m-6-6 6 6-6 6'/></svg>"
}

///|
fn render_masthead() -> String {
  let b = StringBuilder(capacity=3000)
  b.write_string(
    "<header class='masthead'><button type='button' class='brand' data-action='go-today' data-focus='brand' aria-label='Daytoon，回到今天'>" +
    "<img class='brand-wordmark' src='assets/wordmark.svg' alt='Daytoon' width='170' height='45'></button>" +
    "<p class='masthead-note' aria-hidden='true'><span>✦</span> 一本会画画的小日记</p>" +
    "<nav class='masthead-actions' aria-label='手帐操作'>",
  )
  b.write_string(
    "<button type='button' class='top-action' data-action='open-search' data-focus='top-search' aria-label='搜索手帐'>" +
    icon_search() +
    "<span class='top-action-label'>搜索</span></button>",
  )
  b.write_string(
    "<button type='button' class='top-action' data-action='open-settings' data-focus='top-settings' aria-label='设置'>" +
    icon_settings() +
    "<span class='top-action-label'>设置</span></button>",
  )
  b.write_string("</nav></header>")
  b.to_string()
}

///|
fn render_demo_strip() -> String {
  let b = StringBuilder(capacity=900)
  b.write_string(
    "<div class='demo-strip'>" +
    "<span class='demo-stamp'>示例手帐</span>" +
    "<span class='demo-copy'>先随便逛逛。准备好以后，清空示例，从你的今天开始写。</span>" +
    "<button type='button' class='demo-clear' data-action='clear-demo'>清空示例，开始写我的</button>" +
    "</div>",
  )
  b.to_string()
}

///|
fn render_month_stats(
  daily : Int32,
  weekly : Int32,
  top_mood : String,
  top_count : Int32,
) -> String {
  let b = StringBuilder(capacity=500)
  if daily + weekly == 0 {
    b.write_string(
      "<span class='stat-empty'>这个月还是一页留白。</span>",
    )
  } else {
    b.write_string("<span class='stat'><b>\{daily}</b> 篇日手帐</span>")
    b.write_string("<span class='stat-dot' aria-hidden='true'>·</span>")
    b.write_string("<span class='stat'><b>\{weekly}</b> 篇周小结</span>")
    if top_count > 0 {
      b.write_string("<span class='stat-dot' aria-hidden='true'>·</span>")
      b.write_string(
        "<span class='stat stat-mood'>最常出现：\{@core.mood_emoji(top_mood)} \{@core.mood_label(top_mood)} ×\{top_count}</span>",
      )
    }
  }
  b.to_string()
}

///|
fn render_week_ribbon(
  week_start_date : String,
  entry : @core.Entry?,
  selected_date : String,
) -> String {
  let b = StringBuilder(capacity=1500)
  let end_date = @core.week_end(week_start_date)
  match entry {
    Some(item) => {
      let title = @core.display_title(item)
      let selected_class = if selected_date == week_start_date {
        " is-selected"
      } else {
        ""
      }
      b.write_string(
        "<button type='button' class='week-ribbon has-entry\{selected_class}' data-action='select-day' data-value='\{week_start_date}' data-focus='weekly-\{week_start_date}' " +
        "aria-label='打开\{@core.range_label(week_start_date, end_date)}的本周小结：\{escape_html(title)}'>",
      )
      if item.cover != "" {
        b.write_string(
          "<img class='ribbon-thumb' src='\{escape_html(item.cover)}' alt='' width='24' height='24'>",
        )
      }
      b.write_string(
        "<span class='ribbon-kind'>本周小结</span><span class='ribbon-title'>\{escape_html(title)}</span>",
      )
      b.write_string(
        "<span class='ribbon-arrow' aria-hidden='true'>→</span></button>",
      )
    }
    None =>
      b.write_string(
        "<button type='button' class='week-ribbon week-ribbon-empty' data-action='new-weekly' data-value='\{week_start_date}' data-focus='weekly-new-\{week_start_date}' " +
        "aria-label='为\{@core.range_label(week_start_date, end_date)}写本周小结'>" +
        "<span class='ribbon-plus' aria-hidden='true'>＋</span><span>本周小结</span><span class='ribbon-hint'>给这一周留一页</span></button>",
      )
  }
  b.to_string()
}

///|
fn render_calendar() -> String {
  let st = app_state
  let grid = @core.month_grid(st.year, st.month)
  let stats = @core.month_stats(st.entries, st.year, st.month)
  let b = StringBuilder(capacity=20_000)
  b.write_string(
    "<section class='calendar-panel' aria-labelledby='month-title'>",
  )
  b.write_string("<header class='calendar-head'><div class='calendar-heading'>")
  b.write_string(
    "<p class='calendar-kicker'>MY LITTLE DAYTOON <span>手绘日历</span></p>",
  )
  b.write_string(
    "<h1 class='calendar-title' id='month-title'>\{@core.month_title(st.year, st.month)}<span class='month-year'>\{st.year}</span></h1>",
  )
  b.write_string(
    "<p class='calendar-sub'>把普通的一天，画成值得收藏的一格。</p></div>",
  )
  b.write_string(
    "<div class='calendar-nav' role='group' aria-label='切换月份'>" +
    "<button type='button' class='nav-circle' data-action='prev-month' data-focus='prev-month' aria-label='上个月'>" +
    "<span aria-hidden='true'>←</span></button>" +
    "<button type='button' class='nav-today' data-action='go-today' data-focus='go-today'>今天</button>" +
    "<button type='button' class='nav-circle' data-action='next-month' data-focus='next-month' aria-label='下个月'>" +
    "<span aria-hidden='true'>→</span></button>" +
    "</div></header>",
  )
  b.write_string(
    "<div class='calendar-meta'><div class='calendar-stats' aria-label='本月小结'>",
  )
  b.write_string(
    render_month_stats(
      stats.daily_count,
      stats.weekly_count,
      stats.top_mood,
      stats.top_mood_count,
    ),
  )
  b.write_string(
    "</div><span class='calendar-legend' aria-hidden='true'><i></i>每一格，都是一天的形状。</span></div>",
  )

  b.write_string(
    "<div class='weekday-row'><span class='weekday'>一</span><span class='weekday'>二</span><span class='weekday'>三</span><span class='weekday'>四</span><span class='weekday'>五</span><span class='weekday is-weekend'>六</span><span class='weekday is-weekend'>日</span></div>",
  )
  b.write_string(
    "<div class='calendar-weeks' role='group' aria-label='\{st.year}年\{st.month}月'>",
  )
  let week_count = grid.length() / 7
  for w in 0..<week_count {
    let first = grid[w * 7]
    b.write_string("<div class='week-block'><div class='week-ribbon-row'>")
    b.write_string(
      render_week_ribbon(
        first,
        @core.find_entry(st.entries, first, "weekly"),
        st.selected_date,
      ),
    )
    b.write_string("</div><div class='week-grid'>")
    for j in 0..<7 {
      let date = grid[w * 7 + j]
      let day_number = match @core.parse_ymd(date) {
        Some(parts) => parts.day
        None => 1
      }
      let in_month = match @core.parse_ymd(date) {
        Some(parts) => parts.year == st.year && parts.month == st.month
        None => false
      }
      let is_today = date == st.today
      let is_selected = date == st.selected_date
      let daily = @core.find_entry(st.entries, date, "daily")
      let mut label = @core.cn_date(date)
      if is_today {
        label = label + "，今天"
      }
      match daily {
        Some(entry) =>
          label = label + "，日手帐：" + @core.display_title(entry)
        None => label = label + "，空白"
      }
      b.write_string("<button type='button' class='day-cell")
      if !in_month {
        b.write_string(" is-outside")
      }
      if is_today {
        b.write_string(" is-today")
      }
      if is_selected {
        b.write_string(" is-selected")
      }
      b.write_string(
        "' data-action='select-day' data-value='\{date}' data-date='\{date}' data-focus='day-\{date}' aria-label='\{escape_html(label)}'",
      )
      if is_selected {
        b.write_string(" aria-pressed='true'")
      } else {
        b.write_string(" aria-pressed='false'")
      }
      if is_today {
        b.write_string(" aria-current='date'")
      }
      b.write_string(
        "><span class='day-head'><span class='day-number'>\{day_number}</span>",
      )
      if is_today {
        b.write_string("<span class='day-today' aria-hidden='true'>今</span>")
      }
      match daily {
        Some(entry) =>
          if entry.mood != "" {
            b.write_string(
              "<span class='day-mood' aria-hidden='true'>\{@core.mood_emoji(entry.mood)}</span>",
            )
          }
        None => ()
      }
      b.write_string("</span>")
      match daily {
        Some(entry) =>
          if entry.cover != "" {
            let tilt = (day_number * 7 + st.month * 3) % 7 - 3
            b.write_string(
              "<span class='day-sticker' style='--tilt:\{tilt}deg'><img src='\{escape_html(entry.cover)}' alt='' width='70' height='70'></span>",
            )
          } else {
            b.write_string(
              "<span class='day-textonly' aria-hidden='true'>\{escape_html(@core.display_title(entry))}</span>",
            )
          }
        None =>
          b.write_string("<span class='day-add' aria-hidden='true'>＋</span>")
      }
      b.write_string("</button>")
    }
    b.write_string("</div></div>")
  }
  b.write_string("</div>")
  b.write_string(
    "<footer class='calendar-foot'><span><span class='foot-star' aria-hidden='true'>✦</span> 没有大事发生的一天，也值得一张小画。</span></footer>",
  )
  b.write_string("</section>")
  b.to_string()
}

///|
fn render_empty_art() -> String {
  "<div class='empty-collage' aria-hidden='true'>" +
  "<span class='empty-sun'></span>" +
  "<span class='empty-spark empty-spark-a'>✦</span>" +
  "<span class='empty-spark empty-spark-b'>✳</span>" +
  "<div class='empty-polaroid'><div class='empty-polaroid-inner'><span>＋</span></div><i>a little day</i></div>" +
  "<span class='empty-scribble'>⌁</span>" +
  "</div>"
}

///|
fn render_empty_detail(date : String, first_run : Bool) -> String {
  let today = date == app_state.today
  let b = StringBuilder(capacity=3000)
  b.write_string(
    "<aside class='detail-panel' aria-label='选中的日子'><article class='detail-card detail-empty' data-empty-detail='true'>",
  )
  b.write_string(
    "<p class='detail-date-line'><span>\{@core.cn_date(date)} · \{@core.weekday_label(date)}</span>",
  )
  if today {
    b.write_string("<span class='tiny-today'>今天</span>")
  }
  b.write_string("</p>")
  b.write_string(render_empty_art())
  if first_run {
    b.write_string("<p class='detail-kicker'>A PAGE FOR TODAY</p>")
    b.write_string(
      "<h2 class='detail-title'>今天，想留下点什么？</h2>",
    )
    b.write_string(
      "<p class='detail-lede'>拍下一张今天的照片，写几句当时的心情。Daytoon 会把它画成一张小漫画，贴进你的日历。</p>",
    )
    b.write_string(
      "<div class='empty-actions'><button type='button' class='btn btn-primary btn-wide' data-action='new-daily' data-value='\{date}' data-focus='start-daily'>" +
      icon_pen() +
      "写今天的日记</button>" +
      "<button type='button' class='btn btn-ghost' data-action='new-weekly' data-value='\{date}' data-focus='start-weekly'>做本周小结</button></div>",
    )
    b.write_string(
      "<button type='button' class='peek-demo' data-action='load-demo'>先翻翻示例手帐 " +
      icon_arrow() +
      "</button>",
    )
    b.write_string(
      "<p class='detail-footnote'>所有内容只保存在这台设备上。</p>",
    )
  } else {
    b.write_string(
      "<h2 class='detail-title'>这一天还是一张白纸。</h2>",
    )
    b.write_string(
      "<p class='detail-lede'>收下一张照片，或写下此刻的心情。</p>",
    )
    b.write_string(
      "<button type='button' class='btn btn-primary btn-wide' data-action='new-daily' data-value='\{date}' data-focus='write-this-day'>" +
      icon_pen() +
      "写这一天</button>",
    )
    b.write_string(
      "<p class='detail-footnote'>每一格，都可以慢慢填满。</p>",
    )
  }
  b.write_string("</article></aside>")
  b.to_string()
}

///|
fn render_entry_detail(entry : @core.Entry) -> String {
  let b = StringBuilder(capacity=8000)
  let weekly = entry.kind == "weekly"
  let title = @core.display_title(entry)
  let date_text = if weekly {
    @core.range_label(entry.date, @core.week_end(entry.date)) +
    " · 本周小结"
  } else {
    @core.cn_date(entry.date) + " · " + @core.weekday_label(entry.date)
  }
  b.write_string(
    "<article class='detail-card' data-entry-id='\{escape_html(entry.id)}' data-detail-kind='\{entry.kind}'>",
  )
  b.write_string("<div class='detail-date-line'><span>\{date_text}</span>")
  if entry.mood != "" {
    b.write_string(
      "<span class='mood-pill'>\{@core.mood_emoji(entry.mood)} \{@core.mood_label(entry.mood)}</span>",
    )
  }
  b.write_string("</div>")
  if entry.cover != "" {
    let alt = if weekly {
      @core.range_label(entry.date, @core.week_end(entry.date)) +
      "的漫画封面：" +
      title
    } else {
      @core.short_cn_date(entry.date) + "的漫画封面：" + title
    }
    b.write_string(
      "<div class='detail-cover' style='--cover-tint:\{tint_for(entry.motif)}'><span class='cover-tape' aria-hidden='true'></span>" +
      "<img src='\{escape_html(entry.cover)}' alt='\{escape_html(alt)}'></div>",
    )
  }
  b.write_string("<h2 class='detail-title'>\{escape_html(title)}</h2>")
  if entry.body != "" {
    b.write_string("<p class='detail-body'>\{escape_html(entry.body)}</p>")
  }
  if entry.photos.length() > 0 {
    b.write_string("<div class='detail-photos'><p class='detail-photos-title'>")
    b.write_string(
      if weekly {
        "这一周拍下的"
      } else {
        "这一天拍下的"
      },
    )
    b.write_string("</p><div class='photo-strip'>")
    for photo in entry.photos {
      let alt = (if weekly {
          "这一周"
        } else {
          @core.short_cn_date(entry.date)
        }) +
        "的照片：" +
        photo.name
      b.write_string(
        "<img class='detail-photo' src='\{escape_html(photo.url)}' alt='\{escape_html(alt)}' width='68' height='68'>",
      )
    }
    b.write_string("</div></div>")
  }
  if entry.cover_source == "ai" {
    b.write_string(
      "<p class='detail-source'><span aria-hidden='true'>✦</span> 封面由 AI 绘制</p>",
    )
  } else if entry.cover_source == "local" {
    b.write_string(
      "<p class='detail-source'><span aria-hidden='true'>✎</span> 纸片漫画 · 离线手绘</p>",
    )
  } else if entry.cover_source == "sample" {
    b.write_string(
      "<p class='detail-source'><span aria-hidden='true'>✎</span> 纸片漫画 · 示例封面</p>",
    )
  }
  b.write_string(
    "<div class='detail-actions'><button type='button' class='btn btn-soft btn-small' data-action='edit-entry' data-value='\{escape_html(entry.id)}' data-focus='edit-entry'>" +
    icon_pen() +
    "编辑</button>" +
    "<button type='button' class='link-danger' data-action='delete-entry' data-value='\{escape_html(entry.id)}' data-focus='delete-entry'>删除</button></div>",
  )
  b.write_string("</article>")
  b.to_string()
}

///|
fn render_detail() -> String {
  let date = app_state.selected_date
  let daily = @core.find_entry(app_state.entries, date, "daily")
  let weekly = @core.find_entry(app_state.entries, date, "weekly")
  let has_any = match (daily, weekly) {
    (None, None) => false
    _ => true
  }
  if !has_any {
    let mut first_run = false
    match @core.parse_ymd(app_state.today) {
      Some(parts) =>
        first_run = app_state.entries.length() == 0 &&
          date == app_state.today &&
          app_state.year == parts.year &&
          app_state.month == parts.month
      None => ()
    }
    return render_empty_detail(date, first_run)
  }
  let b = StringBuilder(capacity=9000)
  b.write_string("<aside class='detail-panel' aria-label='选中的日子'>")
  match daily {
    Some(entry) => b.write_string(render_entry_detail(entry))
    None => ()
  }
  match weekly {
    Some(entry) => b.write_string(render_entry_detail(entry))
    None => ()
  }
  b.write_string("</aside>")
  b.to_string()
}

///|
fn render_app() -> String {
  let b = StringBuilder(capacity=40_000)
  b.write_string("<div class='app-shell' data-app-view='calendar'>")
  b.write_string(render_masthead())
  if has_demo_entries() {
    b.write_string(render_demo_strip())
  }
  b.write_string("<main class='spread' id='main-content'>")
  b.write_string(render_calendar())
  b.write_string(render_detail())
  b.write_string("</main>")
  match app_state.editor {
    Some(editor) => b.write_string(render_editor(editor))
    None => ()
  }
  if app_state.settings_open {
    b.write_string(render_settings())
  }
  if app_state.search_open {
    b.write_string(render_search())
  }
  if app_state.confirm != "" {
    b.write_string(render_confirm())
  }
  if app_state.flash != "" {
    b.write_string(
      "<div class='toast' id='toast' role='status' aria-live='polite'><span class='toast-mark' aria-hidden='true'>✓</span><span>\{escape_html(app_state.flash)}</span></div>",
    )
  }
  b.write_string("</div>")
  b.to_string()
}
