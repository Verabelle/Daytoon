///|
pub fn mood_keys() -> Array[String] {
  ["happy", "calm", "full", "tired", "down"]
}

///|
pub fn mood_label(key : String) -> String {
  match key {
    "happy" => "开心"
    "calm" => "平静"
    "full" => "充实"
    "tired" => "有点累"
    "down" => "小低落"
    _ => ""
  }
}

///|
pub fn mood_emoji(key : String) -> String {
  match key {
    "happy" => "😊"
    "calm" => "😌"
    "full" => "✨"
    "tired" => "😪"
    "down" => "🌧️"
    _ => ""
  }
}

///|
pub fn display_title(entry : Entry) -> String {
  let trimmed = entry.title.trim().to_owned()
  if trimmed != "" {
    trimmed
  } else if entry.kind == "weekly" {
    "未命名周记"
  } else {
    "未命名日手帐"
  }
}

///|
pub fn entry_id(kind : String, date : String) -> String {
  if kind == "weekly" {
    "w_" + date
  } else {
    "d_" + date
  }
}

///|
pub fn is_weekly(entry : Entry) -> Bool {
  entry.kind == "weekly"
}

///|
pub fn entry_has_text(entry : Entry) -> Bool {
  entry.title.trim() != "" ||
  entry.body.trim() != "" ||
  entry.photos.length() > 0
}

///|
/// Empty string means the entry is ready to save. Messages are shown directly
/// beneath the editor so the rule and the wording stay together.
pub fn validate_entry(entry : Entry) -> String {
  if !is_valid_ymd(entry.date) {
    return "请选择一个有效的日期。"
  }
  if entry.kind != "daily" && entry.kind != "weekly" {
    return "这篇手帐的类型不太对，请重新打开编辑器。"
  }
  if !entry_has_text(entry) {
    return "写点什么，或加一张照片吧。"
  }
  if entry.title.trim().char_length() > 60 {
    return "标题最多写 60 个字。"
  }
  if entry.body.trim().char_length() > 5000 {
    return "正文最多写 5000 个字。"
  }
  if entry.photos.length() > 6 {
    return "每篇最多放 6 张照片。"
  }
  if entry.photos.length() > 0 && entry.cover == "" {
    return "先给主图选一张封面吧。"
  }
  ""
}

///|
pub fn find_entry(
  entries : Array[Entry],
  date : String,
  kind : String,
) -> Entry? {
  for entry in entries {
    if entry.date == date && entry.kind == kind {
      return Some(entry)
    }
  }
  None
}

///|
pub fn find_entry_by_id(entries : Array[Entry], id : String) -> Entry? {
  for entry in entries {
    if entry.id == id {
      return Some(entry)
    }
  }
  None
}

///|
pub fn entries_for_date(entries : Array[Entry], date : String) -> Array[Entry] {
  let matches : Array[Entry] = []
  for entry in entries {
    if entry.date == date {
      matches.push(entry)
    }
  }
  matches
}

///|
/// Insert or replace by stable id, and by the unique (kind, date) key. The app
/// uses `kind,date` for page identity; the id check keeps imports defensive.
pub fn upsert_entry(entries : Array[Entry], next : Entry) -> Array[Entry] {
  let out : Array[Entry] = []
  for entry in entries {
    let same_identity = entry.id == next.id ||
      (entry.kind == next.kind && entry.date == next.date)
    if !same_identity {
      out.push(entry)
    }
  }
  out.push(next)
  out
}

///|
pub fn delete_entry(entries : Array[Entry], id : String) -> Array[Entry] {
  let out : Array[Entry] = []
  for entry in entries {
    if entry.id != id {
      out.push(entry)
    }
  }
  out
}

///|
pub fn entries_for_month(
  entries : Array[Entry],
  year : Int32,
  month : Int32,
) -> Array[Entry] {
  let out : Array[Entry] = []
  for entry in entries {
    match parse_ymd(entry.date) {
      Some(p) => if p.year == year && p.month == month { out.push(entry) }
      None => ()
    }
  }
  out
}

///|
pub fn count_entries(entries : Array[Entry]) -> Int32 {
  entries.length()
}

///|
pub fn sorted_desc(entries : Array[Entry]) -> Array[Entry] {
  let out = entries.copy()
  out.sort_by(fn(a : Entry, b : Entry) -> Int32 {
    if a.date > b.date {
      -1
    } else if a.date < b.date {
      1
    } else if a.updated_at > b.updated_at {
      -1
    } else if a.updated_at < b.updated_at {
      1
    } else {
      0
    }
  })
  out
}

///|
pub fn search_entries(entries : Array[Entry], query : String) -> Array[Entry] {
  let needle = query.trim().to_lower().to_owned()
  if needle == "" {
    return []
  }
  let out : Array[Entry] = []
  for entry in entries {
    let haystack = (entry.title +
    "\n" +
    entry.body +
    "\n" +
    entry.date +
    "\n" +
    entry.mood +
    "\n" +
    mood_label(entry.mood)).to_lower()
    if haystack.contains(needle) {
      out.push(entry)
    }
  }
  sorted_desc(out)
}

///|
pub fn month_stats(
  entries : Array[Entry],
  year : Int32,
  month : Int32,
) -> MonthStats {
  let month_entries = entries_for_month(entries, year, month)
  let mut daily = 0
  let mut weekly = 0
  let mood_counts = [0, 0, 0, 0, 0]
  let keys = mood_keys()
  for entry in month_entries {
    if entry.kind == "weekly" {
      weekly += 1
    } else {
      daily += 1
    }
    for i in 0..<5 {
      if entry.mood == keys[i] {
        mood_counts[i] += 1
      }
    }
  }
  let mut top = ""
  let mut top_count = 0
  for i in 0..<5 {
    if mood_counts[i] > top_count {
      top_count = mood_counts[i]
      top = keys[i]
    }
  }
  MonthStats::{
    daily_count: daily,
    weekly_count: weekly,
    top_mood: top,
    top_mood_count: top_count,
  }
}

///|
pub fn guess_motif(text : String) -> String {
  let t = text.to_lower()
  if t.contains("奶茶") ||
    t.contains("珍珠") ||
    t.contains("milk tea") ||
    t.contains("bubble tea") {
    "milktea"
  } else if t.contains("咖啡") ||
    t.contains("拿铁") ||
    t.contains("coffee") ||
    t.contains("latte") {
    "coffee"
  } else if t.contains("蛋糕") ||
    t.contains("甜点") ||
    t.contains("甜食") ||
    t.contains("面包") ||
    t.contains("cake") ||
    t.contains("dessert") ||
    t.contains("donut") {
    "treat"
  } else if t.contains("花") || t.contains("flower") || t.contains("bouquet") {
    "flowers"
  } else if t.contains("猫") ||
    t.contains("喵") ||
    t.contains("cat") ||
    t.contains("kitten") {
    "cat"
  } else if t.contains("书") ||
    t.contains("阅读") ||
    t.contains("book") ||
    t.contains("read") {
    "book"
  } else if t.contains("夕阳") ||
    t.contains("日落") ||
    t.contains("晚霞") ||
    t.contains("sunset") ||
    t.contains("dusk") {
    "sunset"
  } else if t.contains("雨") ||
    t.contains("伞") ||
    t.contains("rain") ||
    t.contains("umbrella") {
    "rain"
  } else {
    "milktea"
  }
}

///|
test "mood labels follow the requested order" {
  assert_eq(mood_keys(), ["happy", "calm", "full", "tired", "down"])
  assert_eq(mood_label("happy"), "开心")
  assert_eq(mood_label("down"), "小低落")
  assert_eq(mood_emoji("calm"), "😌")
  assert_eq(mood_label("unknown"), "")
}

///|
test "entry ids and display titles" {
  let entry : Entry = {
    id: "d_2026-12-26",
    date: "2026-12-26",
    kind: "daily",
    title: "  ",
    body: "今天喝了奶茶",
    mood: "happy",
    motif: "milktea",
    photos: [],
    cover: "assets/demo-milk-tea.svg",
    cover_source: "sample",
    created_at: "2026-12-26T12:00:00.000Z",
    updated_at: "2026-12-26T12:00:00.000Z",
    is_demo: false,
  }
  assert_eq(display_title(entry), "未命名日手帐")
  assert_eq(entry_id("daily", "2026-12-26"), "d_2026-12-26")
  assert_eq(entry_id("weekly", "2026-12-21"), "w_2026-12-21")
  assert_eq(validate_entry(entry), "")
}

///|
test "entry validation" {
  let empty : Entry = {
    id: "d_2026-12-26",
    date: "2026-12-26",
    kind: "daily",
    title: "",
    body: "",
    mood: "",
    motif: "milktea",
    photos: [],
    cover: "",
    cover_source: "",
    created_at: "",
    updated_at: "",
    is_demo: false,
  }
  assert_eq(validate_entry(empty), "写点什么，或加一张照片吧。")
  let missing_cover = {
    ..empty,
    title: "奶茶",
    photos: [{ url: "data:image/png;base64,AA", palette: [], name: "c.png", }],
  }
  assert_eq(validate_entry(missing_cover), "先给主图选一张封面吧。")
  let too_long = { ..empty, title: "字".repeat(61), }
  assert_eq(validate_entry(too_long), "标题最多写 60 个字。")
  let invalid = { ..empty, title: "测试", date: "2026-02-30", }
  assert_eq(validate_entry(invalid), "请选择一个有效的日期。")
}

///|
test "upsert keeps one page per kind and date" {
  let old : Entry = {
    id: "d_2026-12-26",
    date: "2026-12-26",
    kind: "daily",
    title: "旧",
    body: "旧",
    mood: "",
    motif: "milktea",
    photos: [],
    cover: "a",
    cover_source: "sample",
    created_at: "t0",
    updated_at: "t1",
    is_demo: false,
  }
  let next = { ..old, title: "新", updated_at: "t2", }
  let list = upsert_entry([old], next)
  assert_eq(list.length(), 1)
  assert_eq(list[0].title, "新")
  let weekly = {
    ..next,
    id: "w_2026-12-21",
    date: "2026-12-26",
    kind: "weekly",
    title: "周记",
  }
  let both = upsert_entry(list, weekly)
  assert_eq(both.length(), 2)
  let dropped = delete_entry(both, "w_2026-12-21")
  assert_eq(dropped.length(), 1)
  assert_eq(dropped[0].title, "新")
}

///|
test "month statistics and tie break" {
  let base : Entry = {
    id: "d_2026-12-01",
    date: "2026-12-01",
    kind: "daily",
    title: "a",
    body: "b",
    mood: "calm",
    motif: "milktea",
    photos: [],
    cover: "x",
    cover_source: "sample",
    created_at: "t",
    updated_at: "t",
    is_demo: false,
  }
  let a = base
  let b = { ..base, id: "d_2026-12-02", date: "2026-12-02", mood: "happy", }
  let c = {
    ..base,
    id: "w_2026-12-07",
    date: "2026-12-07",
    kind: "weekly",
    title: "周记",
    mood: "full",
  }
  let d = { ..base, id: "d_2027-01-01", date: "2027-01-01", mood: "tired", }
  let stats = month_stats([a, b, c, d], 2026, 12)
  assert_eq(stats.daily_count, 2)
  assert_eq(stats.weekly_count, 1)
  assert_eq(stats.top_mood, "happy")
  assert_eq(stats.top_mood_count, 1)
}

///|
test "search is local, literal, and newest first" {
  let base : Entry = {
    id: "d_2026-12-01",
    date: "2026-12-01",
    kind: "daily",
    title: "奶茶",
    body: "第一口\n很甜",
    mood: "happy",
    motif: "milktea",
    photos: [],
    cover: "x",
    cover_source: "sample",
    created_at: "t",
    updated_at: "t",
    is_demo: false,
  }
  let other = {
    ..base,
    id: "d_2026-12-03",
    date: "2026-12-03",
    title: "Coffee time",
    body: "flat white",
  }
  let all = [base, other]
  assert_eq(search_entries(all, "奶茶").length(), 1)
  assert_eq(search_entries(all, "COFFEE")[0].title, "Coffee time")
  assert_eq(search_entries(all, "2026-12-03")[0].id, "d_2026-12-03")
  assert_eq(search_entries(all, "  ").length(), 0)
  assert_eq(search_entries(all, "不存在").length(), 0)
}

///|
test "offline motif guesser" {
  assert_eq(guess_motif("今天喝了珍珠奶茶"), "milktea")
  assert_eq(guess_motif("早八人的续命咖啡"), "coffee")
  assert_eq(guess_motif("窗边一束小花"), "flowers")
  assert_eq(guess_motif("猫猫占领书桌"), "cat")
  assert_eq(guess_motif("读了一本好书"), "book")
  assert_eq(guess_motif("晚霞/ROMANTIC SUNSET"), "sunset")
  assert_eq(guess_motif("雨天出门"), "rain")
  assert_eq(guess_motif("普通而可爱的一天"), "milktea")
}
