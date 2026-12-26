///|
fn demo_entry(
  kind : String,
  date : String,
  title : String,
  body : String,
  mood : String,
  motif : String,
  cover : String,
) -> @core.Entry {
  let stamp = date + "T08:00:00.000Z"
  {
    id: "demo-" + kind + "-" + date,
    date,
    kind,
    title,
    body,
    mood,
    motif,
    photos: [],
    cover,
    cover_source: "sample",
    created_at: stamp,
    updated_at: stamp,
    is_demo: true,
  }
}

///|
/// A small example hand-book, anchored around "today" so the calendar feels
/// alive on first launch. Every record is marked is_demo and can be cleared in
/// one action. They are never written into a real backup.
fn demo_entries(today : String) -> Array[@core.Entry] {
  let out : Array[@core.Entry] = []
  guard @core.parse_ymd(today) is Some(day) else { return out }
  let specs : Array[(Int32, String, String, String, String, String)] = [
    (
      22, "下雨天，也有好天气", "出门忘带伞，索性在便利店买了一把透明伞。\n雨点把路灯敲成一圈一圈的光，鞋尖湿了，心情却是干的。\n\n回家煮了一碗热汤，窗玻璃上的雾气替我画了一张笑脸。",
      "calm", "rain", "assets/demo-rain.svg",
    ),
    (
      18, "早八人的续命咖啡", "闹钟响了三遍才起床。路过咖啡店，带走一杯热拿铁。\n第一口下去，才觉得自己终于上线了。\n\n杯套上有一朵歪歪扭扭的小拉花，是我今天收到的第一个拥抱。",
      "tired", "coffee", "assets/demo-coffee.svg",
    ),
    (
      14, "猫猫今天也准时来打卡", "下午在楼下遇到那只橘猫。它端端正正坐在台阶上，像在等谁，又像在巡视自己的王国。\n我蹲下来，它慢吞吞地眨了一下眼睛。\n\n好的，今天也被猫批准了。",
      "happy", "cat", "assets/demo-cat.svg",
    ),
    (
      10, "窝在沙发里，读完了一整章", "窗外起风，我把自己裹进毯子里，泡了一杯热茶。\n书里的主人公终于说出了那句憋了很久的话，我替她松了一口气。\n\n慢一点也没关系，书会等，茶也会等。",
      "calm", "book", "assets/demo-book.svg",
    ),
    (
      6, "落日把回家的路染成了橘子汽水", "下班时抬头，整片天都是橙色的。云像被烤过的棉花糖，边缘亮得发烫。\n我绕到天桥上站了三分钟，什么也没想。\n\n这样的傍晚，值得被好好贴进日历里。",
      "full", "sunset", "assets/demo-sunset.svg",
    ),
    (
      3, "路边买的一小束春天", "花店门口摆着一桶新鲜的洋甘菊，小小一朵，挤在一起热闹极了。\n我挑了一束带回家，插进喝空的牛奶瓶里。\n\n房间一下子亮了起来。",
      "calm", "flowers", "assets/demo-flowers.svg",
    ),
    (
      0, "第一口奶茶，是今天的句号", "下班路上绕了一点远路，去买了一杯热奶茶。\n珍珠在杯底滚来滚去，第一口是甜的，第二口也是。\n\n今天没有发生什么大事，但这一杯，把普通的一天变得值得记下来。",
      "happy", "milktea", "assets/demo-milk-tea.svg",
    ),
  ]
  for spec in specs {
    let (offset, title, body, mood, motif, cover) = spec
    let number = day.day - offset
    if number >= 1 {
      let date = @core.format_ymd(@core.DateParts::{ ..day, day: number, })
      out.push(demo_entry("daily", date, title, body, mood, motif, cover))
    }
  }
  let monday = @core.week_start(today)
  if monday.has_prefix(
      day.year.to_string() +
      "-" +
      (if day.month < 10 { "0" } else { "" }) +
      day.month.to_string(),
    ) {
    out.push(
      demo_entry(
        "weekly", monday, "这一周，慢慢来也没关系", "这个星期没有完成所有想做的事，但认真吃了饭，走了很多路，和朋友打了一通长长的电话。\n周三的傍晚看见了很好的夕阳，周五的咖啡格外好喝。\n\n把这一周折叠成一张小卡片，收好。下周见。",
        "calm", "book", "assets/demo-book.svg",
      ),
    )
  }
  out
}
