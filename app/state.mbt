///|
#derive(ToJson, FromJson, Eq)
pub(all) struct AiConfig {
  mut enabled : Bool
  mut endpoint : String
  mut model : String
  mut api_key : String
  mut prompt : String
}

///|
fn default_ai_config() -> AiConfig {
  AiConfig::{
    enabled: false,
    endpoint: "https://api.openai.com/v1/images/edits",
    model: "gpt-image-1",
    api_key: "",
    prompt: "把照片中的主体变成温暖、简洁的手绘日记贴纸：保留主体、动作和关键配色，圆润的墨线，柔和的纸感上色，干净的米白背景，不要文字。",
  }
}

///|
#derive(ToJson, FromJson)
pub(all) struct SavedState {
  version : Int32
  entries : Array[@core.Entry]
  ai : AiConfig
}

///|
pub(all) struct EditorState {
  mut original_id : String
  mut date : String
  mut kind : String
  mut title : String
  mut body : String
  mut mood : String
  mut motif : String
  mut photos : Array[@core.Photo]
  mut cover : String
  mut cover_source : String
  mut created_at : String
  mut seed : Int32
  mut busy : Bool
  mut ai_error : String
  mut error : String
}

///|
pub(all) struct AppState {
  mut entries : Array[@core.Entry]
  mut today : String
  mut year : Int32
  mut month : Int32
  mut selected_date : String
  mut editor : EditorState?
  mut ai : AiConfig
  mut settings_open : Bool
  mut settings_draft : AiConfig
  mut settings_error : String
  mut confirm : String
  mut confirm_id : String
  mut flash : String
  mut search_open : Bool
  mut search_query : String
  mut search_active : Int32
}

///|
let app_state : AppState = {
  entries: [],
  today: "2026-01-01",
  year: 2026,
  month: 1,
  selected_date: "2026-01-01",
  editor: None,
  ai: default_ai_config(),
  settings_open: false,
  settings_draft: default_ai_config(),
  settings_error: "",
  confirm: "",
  confirm_id: "",
  flash: "",
  search_open: false,
  search_query: "",
  search_active: 0,
}

///|
#derive(FromJson)
priv struct EditorForm {
  title : String
  body : String
}

///|
#derive(FromJson)
priv struct SettingsForm {
  enabled : Bool
  endpoint : String
  model : String
  api_key : String
  prompt : String
}
