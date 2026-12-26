///|
/// A photo stays in the hand-book as a small, local data URL. `palette` holds
/// a handful of colours sampled from the photo by the browser; the offline
/// illustrator uses them to make a sticker feel like it belongs to that moment.
#derive(Eq, ToJson, FromJson)
pub(all) struct Photo {
  url : String
  palette : Array[String]
  name : String
}

///|
/// A diary page. `kind` is "daily" or "weekly"; `mood` is one of `mood_keys()`
/// or an empty string when the writer skipped it. Weekly pages are anchored
/// to the Monday of their week and live in the same calendar as daily pages.
#derive(Eq, ToJson, FromJson)
pub(all) struct Entry {
  id : String
  date : String
  kind : String
  title : String
  body : String
  mood : String
  motif : String
  photos : Array[Photo]
  cover : String
  cover_source : String
  created_at : String
  updated_at : String
  is_demo : Bool
}

///|
/// The complete local snapshot and the backup envelope. Keeping one shape for
/// both makes restore a round-trip of the same MoonBit types.
#derive(Eq, ToJson, FromJson)
pub(all) struct Snapshot {
  version : Int32
  entries : Array[Entry]
}

///|
#derive(Eq)
pub(all) struct MonthStats {
  daily_count : Int32
  weekly_count : Int32
  top_mood : String
  top_mood_count : Int32
}
