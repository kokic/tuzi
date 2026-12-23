///|
fn Model::open_cursor_entry(model : Model, emit : Emit[Msg]) -> (Model, Cmd) {
  guard model.cursor_open_target() is Some(target) else {
    return (model, @rabbita.none)
  }
  model.open_default(target, emit)
}

///|
fn Model::open_entry_at_row(
  model : Model,
  idx : PaneSide,
  row : Int32,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let pane = model.pane_at(idx)
  guard pane.visible_entries.get(row) is Some(entry) else {
    return (model, @rabbita.none)
  }
  let path = pane.path.join(Path("./\{entry.name}"))
  model.open_default({ pane: idx, path, entry, }, emit)
}

///|
fn encode_uri_component(value : String) -> String {
  @js.globalThis.apply_with_string("encodeURIComponent", [value])
}

///|
fn Path::file_url(path : Path) -> String {
  let name = encode_uri_component(path.basename())
  let encoded_path = encode_uri_component(path.to_string())
  "/api/file/\{name}?path=\{encoded_path}"
}

///|
fn Path::image_url(path : Path) -> String {
  let encoded_path = encode_uri_component(path.to_string())
  "/api/image?path=\{encoded_path}"
}

///|
fn Model::open_parent_directory(model : Model) -> (Model, Cmd) {
  let pane = model.pane_at(model.active)
  let parent = pane.path.dirname()
  guard parent != pane.path else { return (model, @rabbita.none) }
  model.navigate_to_directory(model.active, parent)
}

///|
fn Model::update_panes(
  model : Model,
  msg : PaneMsg,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  match msg {
    ReloadPane(idx) =>
      (
        model.invalidate_panes(left=idx == Left, right=idx == Right),
        @rabbita.none,
      )
    ListLoaded(targets, path, result) => {
      let model = model.receive_listing(targets, result)
      guard result is Ok(entries) else { return (model, @rabbita.none) }
      let targets = targets.filter(target => {
        let stack = model.stack_at(target.pane)
        let matches = (pane : Pane) => {
          pane.id == target.view_id && pane.request_id == target.request_id
        }
        matches(stack.current) || stack.parents.any(matches)
      })
      guard !targets.is_empty() else { return (model, @rabbita.none) }
      let names = entries
        .filter(entry => entry.is_dir())
        .map(entry => entry.name)
      guard !names.is_empty() else { return (model, @rabbita.none) }
      (
        model,
        request_api(
          "/api/directory-counts",
          body=ToJson::to_json(@tuzi.DirectoryCountsRequest::{ path, names, }),
          result => emit(PaneEvent(DirectoryCountsLoaded(targets, result))),
        ),
      )
    }
    DirectoryCountsLoaded(targets, result) =>
      (model.receive_directory_counts(targets, result), @rabbita.none)
    GotoPath(idx, path) => model.navigate_to_directory(idx, path)
    Activate(idx) => ({ ..model, active: idx, }, @rabbita.none)
    Click(idx, row) => {
      let pane = model.pane_at(idx)
      (
        {
          ..model,
          panes: set_pane(model.panes, idx, {
            ..pane,
            cursor: pane.visible_entries.get(row).map(entry => entry.name),
          }),
        },
        @rabbita.none,
      )
    }
    DblClick(idx, row) => model.open_entry_at_row(idx, row, emit)
  }
}

///|
fn Model::apply_goto(
  model : Model,
  pane : PaneSide,
  path : Path,
  entries : Array[Entry],
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let (model, nav) = model.close_dialog().navigate_to_directory(pane, path)
  let view = model.pane_at(pane).begin_loading()
  let target = { pane, view_id: view.id, request_id: view.request_id, }
  let model = { ..model, panes: set_pane(model.panes, pane, view), }
  let loaded = PaneMsg::ListLoaded([target], path, Ok(entries))
  let (model, counts) = model.update_panes(loaded, emit)
  (model, @rabbita.batch([nav, counts]))
}

///|
fn Model::scroll_to_cursor(model : Model) -> Cmd {
  let pane = model.pane_at(model.active)
  guard pane.cursor is Some(_) else { return @rabbita.none }
  let row = pane.cursor_index().unwrap_or(0)
  let id = "pane-\{model.active.index()}-view-\{pane.id}-row-\{row}"
  @cmd.custom_cmd(kind=AfterRender, _ => {
    guard @dom.document().get_element_by_id(id).to_option() is Some(node) else {
      return
    }
    node.scroll_into_view_with_options(
      block="nearest",
      inline="nearest",
      container="nearest",
    )
  })
}

///|
fn Model::sync_other_pane_path(model : Model) -> (Model, Cmd) {
  model.navigate_to_directory(
    model.active.other(),
    model.pane_at(model.active).path,
    activate=false,
  )
}

///|
fn Model::navigate_to_directory(
  model : Model,
  idx : PaneSide,
  path : Path,
  activate~ : Bool = true,
) -> (Model, Cmd) {
  let updated = { ..model, active: if activate { idx } else { model.active }, }.map_stack(
    idx,
    stack => stack.navigate(path),
  )
  (updated, @rabbita.none)
}
