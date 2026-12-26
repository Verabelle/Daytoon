///|
/// The first screen of the book. Later commits grow this into the full
/// calendar workspace while JavaScript only handles the browser boundary.
#export_name("daytoon_boot")
pub fn daytoon_boot(_saved_json : String, _today : String) -> String {
  let page =
    "<main class=\"launch-shell\"><section class=\"launch-card\">" +
    "<div class=\"launch-art\" aria-hidden=\"true\">" +
    "<img class=\"launch-mark\" src=\"assets/logo-mark.svg\" alt=\"\">" +
    "<span class=\"launch-spark spark-a\">✦</span>" +
    "<span class=\"launch-spark spark-b\">✳</span>" +
    "<span class=\"launch-scribble\">⌁</span></div>" +
    "<p class=\"eyebrow\">A LITTLE CARTOON FOR EVERY DAY</p>" +
    "<h1>把今天，<em>画进</em><br>日历里。</h1>" +
    "<p class=\"launch-lede\">收下一张今天或这周的照片，让 AI 把它画成一张小漫画，贴在日历上。点开那一格，那天的心情和故事都在。</p>" +
    "<div class=\"launch-tape\"><span>照片</span><span>→</span><span>漫画</span><span>→</span><span>日记</span></div>" +
    "<p class=\"launch-foot\">Daytoon · 一本会画画的小日记</p>" +
    "</section></main>"
  page
}

///|
/// Empty snapshot until the local repository lands. The browser treats this
/// as an opaque string, so its shape can evolve without touching boot code.
#export_name("daytoon_snapshot")
pub fn daytoon_snapshot() -> String {
  ""
}

///|
test "boot returns the Daytoon shell" {
  let page = daytoon_boot("", "2026-12-26")
  assert_true(page.contains("Daytoon"))
  assert_true(page.contains("把今天"))
}
