///|
/// Current snapshot schema. Increment when a migration is needed.
pub const SNAPSHOT_VERSION : Int32 = 1

///|
pub fn encode_snapshot(entries : Array[Entry]) -> String {
  let snapshot : Snapshot = { version: SNAPSHOT_VERSION, entries, }
  @json.ToJson::to_json(snapshot).stringify()
}

///|
/// Returns None for malformed JSON, a future schema, or invalid records. A
/// failed restore must never panic or silently overwrite the local snapshot.
pub fn decode_snapshot(raw : String) -> Array[Entry]? {
  if raw.trim() == "" {
    return None
  }
  try {
    let snapshot : Snapshot = @json.from_json(@json.parse(raw))
    if snapshot.version != SNAPSHOT_VERSION {
      return None
    }
    for entry in snapshot.entries {
      if !is_valid_ymd(entry.date) || entry.id == "" {
        return None
      }
      if entry.kind != "daily" && entry.kind != "weekly" {
        return None
      }
      if entry.kind == "weekly" && weekday_index(entry.date) != 0 {
        return None
      }
      if entry.photos.length() > 6 {
        return None
      }
    }
    Some(snapshot.entries)
  } catch {
    _ => None
  }
}

///|
test "snapshot round trip keeps Chinese, newlines, and photos" {
  let photo : Photo = {
    url: "data:image/webp;base64,AAAA+/==",
    palette: ["#f4c7a1", "#3D2A3D"],
    name: "今天的奶茶.png",
  }
  let entry : Entry = {
    id: "d_2026-12-26",
    date: "2026-12-26",
    kind: "daily",
    title: "奶茶的一天",
    body: "第一口很甜。\n第二口也甜。\n\n下次还喝。",
    mood: "happy",
    motif: "milktea",
    photos: [photo],
    cover: "data:image/svg+xml,%3Csvg%3E",
    cover_source: "local",
    created_at: "2026-12-26T12:00:00.000Z",
    updated_at: "2026-12-26T12:01:00.000Z",
    is_demo: false,
  }
  let raw = encode_snapshot([entry])
  assert_true(raw.contains("奶茶的一天"))
  let restored = decode_snapshot(raw)
  guard restored is Some(entries) else { fail("snapshot did not decode") }
  assert_eq(entries.length(), 1)
  assert_true(entries[0] == entry)
}

///|
test "malformed or future snapshots are rejected" {
  assert_true(decode_snapshot("") is None)
  assert_true(decode_snapshot("not json") is None)
  assert_true(decode_snapshot("{\"version\":999,\"entries\":[]}") is None)
  let good = encode_snapshot([])
  guard decode_snapshot(good) is Some(entries) else {
    fail("empty snapshot should decode")
  }
  assert_eq(entries.length(), 0)
}
