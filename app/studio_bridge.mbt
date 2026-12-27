///|
/// Offline covers are a small, hand-drawn sticker wardrobe. AI is optional;
/// the diary should still feel illustrated without any key or network.
fn motif_cover_path(motif : String) -> String {
  match motif {
    "milktea" => "assets/demo-milk-tea.svg"
    "coffee" => "assets/demo-coffee.svg"
    "treat" => "assets/demo-treat.svg"
    "flowers" => "assets/demo-flowers.svg"
    "cat" => "assets/demo-cat.svg"
    "book" => "assets/demo-book.svg"
    "sunset" => "assets/demo-sunset.svg"
    "rain" => "assets/demo-rain.svg"
    _ => "assets/demo-milk-tea.svg"
  }
}

///|
fn motif_options() -> Array[(String, String, String)] {
  [
    ("milktea", "🧋", "奶茶"),
    ("coffee", "☕", "咖啡"),
    ("treat", "🍰", "甜点"),
    ("flowers", "💐", "小花"),
    ("cat", "🐈", "猫猫"),
    ("book", "📖", "书"),
    ("sunset", "🌅", "日落"),
    ("rain", "☔", "下雨"),
  ]
}

///|
fn motif_label(motif : String) -> String {
  for option in motif_options() {
    let (key, _, label) = option
    if key == motif {
      return label
    }
  }
  "奶茶"
}

///|
fn refresh_local_cover(editor : EditorState) -> Unit {
  if editor.photos.length() == 0 {
    editor.cover = ""
    editor.cover_source = ""
  } else {
    editor.cover = motif_cover_path(editor.motif)
    editor.cover_source = "local"
  }
}

///|
fn photo_index(raw : String) -> Int32 {
  @string.parse_int(raw) catch {
    _ => -1
  }
}

///|
fn remove_photo(index_raw : String) -> Unit {
  guard app_state.editor is Some(editor) else { return }
  let index = photo_index(index_raw)
  if index < 0 || index >= editor.photos.length() {
    return
  }
  let next : Array[@core.Photo] = []
  for i in 0..<editor.photos.length() {
    if i != index {
      next.push(editor.photos[i])
    }
  }
  editor.photos = next
  editor.ai_error = ""
  if next.length() == 0 {
    editor.cover = ""
    editor.cover_source = ""
  } else if index == 0 {
    editor.seed = 0
    refresh_local_cover(editor)
  }
}

///|
fn make_main_photo(index_raw : String) -> Unit {
  guard app_state.editor is Some(editor) else { return }
  let index = photo_index(index_raw)
  if index <= 0 || index >= editor.photos.length() {
    return
  }
  let next : Array[@core.Photo] = []
  next.push(editor.photos[index])
  for i in 0..<editor.photos.length() {
    if i != index {
      next.push(editor.photos[i])
    }
  }
  editor.photos = next
  editor.seed = 0
  editor.ai_error = ""
  refresh_local_cover(editor)
}

///|
#export_name("daytoon_add_photo")
pub fn daytoon_add_photo(raw : String) -> String {
  guard app_state.editor is Some(editor) else { return render_app() }
  if editor.photos.length() >= 6 {
    editor.error = "每篇最多放 6 张照片。"
    return render_app()
  }
  try {
    let photo : @core.Photo = @json.from_json(@json.parse(raw))
    let was_empty = editor.photos.length() == 0
    editor.photos.push(photo)
    editor.error = ""
    editor.ai_error = ""
    if was_empty {
      editor.motif = @core.guess_motif(editor.title + " " + editor.body)
      editor.seed = 0
      refresh_local_cover(editor)
    }
  } catch {
    _ => editor.error = "这张照片打不开，请换一张试试。"
  }
  render_app()
}

///|
#derive(ToJson)
priv struct AiRequest {
  endpoint : String
  model : String
  prompt : String
  api_key : String
  image : String
}

///|
/// The browser asks for this only after the user explicitly chose "用 AI 再画
/// 一张". Only the main photo, the saved endpoint/model, and the style prompt
/// leave the device; title, body, mood and other photos never do.
fn build_ai_request() -> String {
  match app_state.editor {
    Some(editor) =>
      if editor.busy &&
        editor.photos.length() > 0 &&
        app_state.ai.enabled &&
        app_state.ai.api_key.trim() != "" {
        let request : AiRequest = {
          endpoint: app_state.ai.endpoint.trim().to_owned(),
          model: app_state.ai.model.trim().to_owned(),
          prompt: if app_state.ai.prompt.trim() == "" {
            default_ai_config().prompt
          } else {
            app_state.ai.prompt.trim().to_owned()
          },
          api_key: app_state.ai.api_key.trim().to_owned(),
          image: editor.photos[0].url,
        }
        @json.ToJson::to_json(request).stringify()
      } else {
        ""
      }
    None => ""
  }
}
