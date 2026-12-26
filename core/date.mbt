///|
pub(all) struct DateParts {
  year : Int32
  month : Int32
  day : Int32
}

///|
pub fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  if month == 2 {
    if is_leap_year(year) {
      29
    } else {
      28
    }
  } else if month == 4 || month == 6 || month == 9 || month == 11 {
    30
  } else if month >= 1 && month <= 12 {
    31
  } else {
    0
  }
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
pub fn format_ymd(date : DateParts) -> String {
  date.year.to_string() + "-" + pad2(date.month) + "-" + pad2(date.day)
}

///|
fn parse_int_or_negative(s : String) -> Int32 {
  @string.parse_int(s) catch {
    _ => -1
  }
}

///|
pub fn parse_ymd(s : String) -> DateParts? {
  if s.length() != 10 || s[4:5] != "-" || s[7:8] != "-" {
    return None
  }
  let year = parse_int_or_negative(s[0:4].to_owned())
  let month = parse_int_or_negative(s[5:7].to_owned())
  let day = parse_int_or_negative(s[8:10].to_owned())
  if year < 1 || year > 9999 || month < 1 || month > 12 {
    return None
  }
  if day < 1 || day > days_in_month(year, month) {
    return None
  }
  Some(DateParts::{ year, month, day, })
}

///|
pub fn is_valid_ymd(s : String) -> Bool {
  match parse_ymd(s) {
    Some(_) => true
    None => false
  }
}

///|
/// Howard Hinnant's civil-calendar algorithm: days since 1970-01-01.
pub fn days_from_civil(year : Int32, month : Int32, day : Int32) -> Int32 {
  let y = if month <= 2 { year - 1 } else { year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = (month + 9) % 12
  let doy = (153 * mp + 2) / 5 + day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Inverse of `days_from_civil`.
pub fn civil_from_days(days : Int32) -> DateParts {
  let z = days + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y0 = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let day = doy - (153 * mp + 2) / 5 + 1
  let month = if mp < 10 { mp + 3 } else { mp - 9 }
  let year = if month <= 2 { y0 + 1 } else { y0 }
  DateParts::{ year, month, day, }
}

///|
/// Monday-first weekday: Monday is 0, Sunday is 6.
pub fn weekday_index(date : String) -> Int32 {
  match parse_ymd(date) {
    Some(p) => {
      let days = days_from_civil(p.year, p.month, p.day)
      (days + 3) % 7
    }
    None => 0
  }
}

///|
pub fn weekday_label_index(index : Int32) -> String {
  match index {
    0 => "周一"
    1 => "周二"
    2 => "周三"
    3 => "周四"
    4 => "周五"
    5 => "周六"
    6 => "周日"
    _ => ""
  }
}

///|
pub fn weekday_label(date : String) -> String {
  weekday_label_index(weekday_index(date))
}

///|
pub fn add_days(date : String, delta : Int32) -> String {
  match parse_ymd(date) {
    Some(p) => {
      let days = days_from_civil(p.year, p.month, p.day) + delta
      format_ymd(civil_from_days(days))
    }
    None => date
  }
}

///|
pub fn shift_month(
  year : Int32,
  month : Int32,
  delta : Int32,
) -> (Int32, Int32) {
  let total = year * 12 + (month - 1) + delta
  let next_year = total / 12
  let next_month = total % 12 + 1
  (next_year, next_month)
}

///|
/// A Monday-first grid covering the whole month. Its length is a multiple of
/// seven and only contains the weeks the month actually needs (5 or 6).
pub fn month_grid(year : Int32, month : Int32) -> Array[String] {
  let first = format_ymd(DateParts::{ year, month, day: 1, })
  let offset = weekday_index(first)
  let day_count = days_in_month(year, month)
  let week_count = (offset + day_count + 6) / 7
  let cell_count = week_count * 7
  let start_day = days_from_civil(year, month, 1) - offset
  let cells : Array[String] = []
  for i in 0..<cell_count {
    cells.push(format_ymd(civil_from_days(start_day + i)))
  }
  cells
}

///|
pub fn week_start(date : String) -> String {
  add_days(date, -weekday_index(date))
}

///|
pub fn week_end(date : String) -> String {
  add_days(week_start(date), 6)
}

///|
pub fn cn_date(date : String) -> String {
  match parse_ymd(date) {
    Some(p) =>
      p.year.to_string() +
      "年" +
      p.month.to_string() +
      "月" +
      p.day.to_string() +
      "日"
    None => date
  }
}

///|
pub fn short_cn_date(date : String) -> String {
  match parse_ymd(date) {
    Some(p) => p.month.to_string() + "月" + p.day.to_string() + "日"
    None => date
  }
}

///|
pub fn range_label(start : String, end : String) -> String {
  match (parse_ymd(start), parse_ymd(end)) {
    (Some(a), Some(b)) => {
      let left = a.year.to_string() +
        "年" +
        a.month.to_string() +
        "月" +
        a.day.to_string() +
        "日"
      let right = if a.year == b.year {
        b.month.to_string() + "月" + b.day.to_string() + "日"
      } else {
        b.year.to_string() +
        "年" +
        b.month.to_string() +
        "月" +
        b.day.to_string() +
        "日"
      }
      left + " — " + right
    }
    _ => start + " — " + end
  }
}

///|
pub fn month_title(year : Int32, month : Int32) -> String {
  let names = [
    "一月", "二月", "三月", "四月", "五月", "六月", "七月", "八月",
    "九月", "十月", "十一月", "十二月",
  ]
  if month >= 1 && month <= 12 {
    names[month - 1]
  } else {
    year.to_string() + "年" + month.to_string() + "月"
  }
}

///|
test "leap years and month lengths" {
  assert_true(is_leap_year(2000))
  assert_true(is_leap_year(2024))
  assert_true(!is_leap_year(1900))
  assert_true(!is_leap_year(2026))
  assert_eq(days_in_month(2024, 2), 29)
  assert_eq(days_in_month(2026, 2), 28)
  assert_eq(days_in_month(2026, 12), 31)
  assert_eq(days_in_month(2026, 4), 30)
}

///|
test "strict date parsing" {
  assert_true(is_valid_ymd("2024-02-29"))
  assert_true(!is_valid_ymd("2026-02-29"))
  assert_true(!is_valid_ymd("2026-13-01"))
  assert_true(!is_valid_ymd("2026-00-10"))
  assert_true(!is_valid_ymd("2026-12-32"))
  assert_true(!is_valid_ymd("2026/12/26"))
  assert_true(!is_valid_ymd("hello"))
}

///|
test "weekday of known dates" {
  assert_eq(weekday_index("2026-12-26"), 5)
  assert_eq(weekday_label("2026-12-26"), "周六")
  assert_eq(weekday_index("2024-02-29"), 3)
  assert_eq(weekday_index("1970-01-01"), 3)
  assert_eq(weekday_index("2000-01-01"), 5)
}

///|
test "date arithmetic crosses boundaries" {
  assert_eq(add_days("2026-12-31", 1), "2027-01-01")
  assert_eq(add_days("2027-01-01", -1), "2026-12-31")
  assert_eq(add_days("2024-02-28", 1), "2024-02-29")
  assert_eq(add_days("2024-02-29", 1), "2024-03-01")
}

///|
test "month shifting across years" {
  assert_eq(shift_month(2026, 12, 1), (2027, 1))
  assert_eq(shift_month(2027, 1, -1), (2026, 12))
  assert_eq(shift_month(2026, 6, 0), (2026, 6))
}

///|
test "calendar grids for 2026" {
  let dec = month_grid(2026, 12)
  assert_eq(dec.length(), 35)
  assert_eq(dec[0], "2026-11-30")
  assert_eq(dec[34], "2027-01-03")
  let feb = month_grid(2026, 2)
  assert_eq(feb.length(), 35)
  assert_eq(feb[0], "2026-01-26")
  assert_eq(feb[34], "2026-03-01")
  let feb_2027 = month_grid(2027, 2)
  assert_eq(feb_2027.length(), 28)
  assert_eq(feb_2027[0], "2027-02-01")
}

///|
test "week range across the year" {
  assert_eq(week_start("2026-12-26"), "2026-12-21")
  assert_eq(week_end("2026-12-26"), "2026-12-27")
  assert_eq(week_start("2027-01-01"), "2026-12-28")
  assert_eq(
    range_label("2026-12-28", "2027-01-03"),
    "2026年12月28日 — 2027年1月3日",
  )
  assert_eq(
    range_label("2026-12-21", "2026-12-27"),
    "2026年12月21日 — 12月27日",
  )
}
