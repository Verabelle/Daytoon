///|
test "daily write, weekly anchor, search, delete and clear-demo flows" {
  ignore(daytoon_boot("", "2026-12-26"))
  assert_eq(app_state.entries.length(), 8)

  ignore(
    daytoon_dispatch("select-day", "2026-12-05", "2026-12-26T12:00:00.000Z"),
  )
  ignore(daytoon_dispatch("new-daily", "", "2026-12-26T12:00:00.000Z"))
  daytoon_sync_editor(
    "{\"title\":\"测试的下午\",\"body\":\"今天试写了 Daytoon。\"}",
  )
  ignore(daytoon_dispatch("editor-mood", "happy", "2026-12-26T12:00:00.000Z"))
  ignore(daytoon_dispatch("save-editor", "", "2026-12-26T12:00:00.000Z"))
  assert_eq(app_state.entries.length(), 9)
  guard @core.find_entry(app_state.entries, "2026-12-05", "daily")
    is Some(written) else {
    fail("the daily page should exist")
  }
  assert_eq(written.id, "d_2026-12-05")
  assert_eq(written.title, "测试的下午")
  assert_eq(written.mood, "happy")
  assert_true(!written.is_demo)

  ignore(
    daytoon_dispatch("new-weekly", "2026-12-07", "2026-12-26T12:00:00.000Z"),
  )
  daytoon_sync_editor(
    "{\"title\":\"一整周的小花与慢生活\",\"body\":\"把七天折起来，刚好是一页。\"}",
  )
  ignore(daytoon_dispatch("save-editor", "", "2026-12-26T12:01:00.000Z"))
  assert_eq(app_state.entries.length(), 10)
  guard @core.find_entry(app_state.entries, "2026-12-07", "weekly")
    is Some(weekly) else {
    fail("the weekly page should be anchored on Monday")
  }
  assert_eq(weekly.id, "w_2026-12-07")
  assert_eq(app_state.selected_date, "2026-12-07")

  ignore(daytoon_dispatch("open-search", "", "2026-12-26T12:02:00.000Z"))
  assert_true(app_state.search_open)
  ignore(
    daytoon_dispatch(
      "search-set", "测试的下午", "2026-12-26T12:02:00.000Z",
    ),
  )
  let results = @core.search_entries(app_state.entries, app_state.search_query)
  assert_eq(results.length(), 1)
  ignore(
    daytoon_dispatch("search-select", results[0].id, "2026-12-26T12:02:00.000Z"),
  )
  assert_true(!app_state.search_open)
  assert_eq(app_state.selected_date, "2026-12-05")

  ignore(
    daytoon_dispatch("delete-entry", weekly.id, "2026-12-26T12:03:00.000Z"),
  )
  assert_eq(app_state.confirm, "delete-entry")
  ignore(daytoon_dispatch("confirm-no", "", "2026-12-26T12:03:00.000Z"))
  assert_eq(app_state.entries.length(), 10)
  ignore(
    daytoon_dispatch("delete-entry", weekly.id, "2026-12-26T12:03:00.000Z"),
  )
  ignore(daytoon_dispatch("confirm-yes", "", "2026-12-26T12:03:00.000Z"))
  assert_eq(app_state.entries.length(), 9)
  assert_true(
    @core.find_entry(app_state.entries, "2026-12-07", "weekly") is None,
  )

  ignore(daytoon_dispatch("clear-demo", "", "2026-12-26T12:04:00.000Z"))
  assert_eq(app_state.confirm, "clear-demo")
  ignore(daytoon_dispatch("confirm-yes", "", "2026-12-26T12:04:00.000Z"))
  assert_eq(app_state.entries.length(), 1)
  assert_eq(app_state.entries[0].title, "测试的下午")

  guard @core.decode_snapshot(daytoon_export_json()) is Some(exported) else {
    fail("the real entry should export")
  }
  assert_eq(exported.length(), 1)
  assert_eq(exported[0].title, "测试的下午")
}

///|
test "AI request keeps title and body out, and export excludes secrets" {
  ignore(daytoon_boot("", "2026-12-26"))
  ignore(
    daytoon_dispatch("select-day", "2026-12-05", "2026-12-26T12:00:00.000Z"),
  )
  ignore(daytoon_dispatch("new-daily", "", "2026-12-26T12:00:00.000Z"))
  daytoon_sync_editor(
    "{\"title\":\"想请 AI 画一张\",\"body\":\"标题和正文不应该离开设备。\"}",
  )
  ignore(daytoon_dispatch("save-editor", "", "2026-12-26T12:00:00.000Z"))
  guard @core.find_entry(app_state.entries, "2026-12-05", "daily")
    is Some(saved) else {
    fail("saved entry not found")
  }
  ignore(daytoon_dispatch("edit-entry", saved.id, "2026-12-26T12:00:00.000Z"))
  ignore(daytoon_dispatch("generate-ai", "", "2026-12-26T12:00:00.000Z"))
  assert_eq(daytoon_ai_request(), "")
  guard app_state.editor is Some(editor) else {
    fail("editor should stay open")
  }
  assert_true(editor.ai_error != "")

  ignore(daytoon_dispatch("open-settings", "", "2026-12-26T12:00:00.000Z"))
  daytoon_sync_settings(
    "{\"enabled\":true,\"endpoint\":\"http://127.0.0.1:9999/v1/images/edits\",\"model\":\"mock-model\",\"api_key\":\"sk-local-secret\",\"prompt\":\"画成一张手绘贴纸\"}",
  )
  ignore(daytoon_dispatch("save-settings", "", "2026-12-26T12:00:00.000Z"))
  assert_true(app_state.ai.enabled)
  assert_eq(app_state.ai.api_key, "sk-local-secret")
  assert_true(!app_state.settings_open)
  assert_true(app_state.editor is Some(_))

  ignore(
    daytoon_add_photo(
      "{\"url\":\"data:image/webp;base64,AAAA\",\"palette\":[\"#F6BD60\"],\"name\":\"tea.png\"}",
    ),
  )
  guard app_state.editor is Some(editor_with_photo) else {
    fail("editor should be open with a photo")
  }
  assert_eq(editor_with_photo.photos.length(), 1)
  assert_eq(editor_with_photo.cover_source, "local")

  ignore(daytoon_dispatch("generate-ai", "", "2026-12-26T12:00:00.000Z"))
  let request = daytoon_ai_request()
  assert_true(request.contains("\"api_key\":\"sk-local-secret\""))
  assert_true(request.contains("\"image\":\"data:image/webp;base64,AAAA\""))
  assert_true(request.contains("\"prompt\":\"画成一张手绘贴纸\""))
  assert_true(request.contains("\"model\":\"mock-model\""))
  assert_true(!request.contains("想请 AI 画一张"))
  assert_true(!request.contains("标题和正文"))

  ignore(
    daytoon_dispatch(
      "ai-success", "data:image/webp;base64,BBBB", "2026-12-26T12:00:00.000Z",
    ),
  )
  guard app_state.editor is Some(ai_editor) else {
    fail("editor should stay open")
  }
  assert_eq(ai_editor.cover_source, "ai")
  assert_eq(ai_editor.busy, false)
  assert_eq(ai_editor.cover, "data:image/webp;base64,BBBB")

  let exported = daytoon_export_json()
  assert_true(!exported.contains("sk-local-secret"))
  assert_true(!exported.contains("api_key"))
  assert_true(!exported.contains("127.0.0.1:9999"))
  assert_true(!exported.contains("画成一张手绘贴纸"))
  assert_true(exported.contains("想请 AI 画一张"))
}
