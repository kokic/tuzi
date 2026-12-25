///|
// A view belongs to one directory. Reordering its entries must not change
// either the DOM identity or the event target of a surviving name.
priv struct EntryRef {
  pane : PaneSide
  view_id : Int32
  name : String
}

///|
fn EntryRef::dom_id(self : EntryRef) -> String {
  // Hex keeps arbitrary names disjoint from RUI's hyphenated ID suffixes.
  let name = @hex.encode(@utf8.encode(self.name))
  "pane-\{self.pane.index()}-view-\{self.view_id}-entry-\{name}"
}

///|
fn EntryRef::menu_id(self : EntryRef) -> String {
  self.dom_id() + "-open"
}

///|
fn Model::cursor_ref(model : Model) -> EntryRef? {
  let pane = model.pane_at(model.active)
  pane.cursor.map(name => { pane: model.active, view_id: pane.id, name, })
}

///|
priv enum EntryEvent {
  Click
  Open
  Locate
  Menu(MenuAction)
}

///|
fn Model::update_entry(
  model : Model,
  key : EntryRef,
  event : EntryEvent,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let pane = model.pane_at(key.pane)
  guard pane.id == key.view_id &&
    pane.entries.iter().find_first(entry => entry.name == key.name)
    is Some(entry) else {
    return (model, @rabbita.none)
  }
  fn target() -> OpenTarget {
    { pane: key.pane, path: pane.path.join(Path("./\{entry.name}")), entry, }
  }
  fn focus(selected : Set[String]) -> Model {
    let pane = { ..pane, cursor: Some(key.name), selected, }
    { ..model, active: key.pane, panes: set_pane(model.panes, key.pane, pane), }
  }
  match event {
    Click => (focus(pane.selected), @rabbita.none)
    Locate => {
      let updated = focus(pane.selected).close_dialog()
      (updated, updated.scroll_to_cursor())
    }
    Open => model.open_default(target(), emit)
    Menu(OpenWith(id)) => model.execute_opener(target(), id, emit)
    Menu(File(action)) => {
      let updated = focus(
        if pane.selected.contains(key.name) {
          pane.selected
        } else {
          Set([])
        },
      )
      updated.execute_file_action(action, updated.file_action_context(), emit)
    }
  }
}
