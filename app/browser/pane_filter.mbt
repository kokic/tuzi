///|
fn Model::filter_text(model : Model, idx : PaneSide) -> String {
  match idx {
    Left => model.filters.0
    Right => model.filters.1
  }
}

///|
fn Model::entry_filter(model : Model, idx : PaneSide) -> String? {
  let filter = model.filter_text(idx)
  guard !filter.is_empty() else { None }
  Some(filter)
}

///|
fn Model::with_filter(model : Model, idx : PaneSide, text : String) -> Model {
  guard text != model.filter_text(idx) else { return model }
  let filter : String? = if text.is_empty() { None } else { Some(text) }
  let filters = match idx {
    Left => (text, model.filters.1)
    Right => (model.filters.0, text)
  }
  { ..model, filters, }.map_stack(idx, stack => {
    stack.map_views(pane => pane.with_filter(filter?))
  })
}

///|
fn Model::sort_order(model : Model, idx : PaneSide) -> SortMode {
  model.stack_at(idx).sort
}

///|
fn Model::cycle_sort_order(model : Model, idx : PaneSide) -> Model {
  model.with_sort_order(idx, model.sort_order(idx).next())
}

///|
fn Model::with_sort_order(
  model : Model,
  idx : PaneSide,
  sort : SortMode,
) -> Model {
  guard model.sort_order(idx) != sort else { return model }
  model.map_stack(idx, stack => {
    ..stack.map_views(pane => {
      pane.with_entries(pane.entries, sort, filter?=model.entry_filter(idx))
    }),
    sort,
  })
}

///|
fn Pane::with_filter(pane : Pane, filter? : String) -> Pane {
  let entries = filter.map_or(pane.entries, query => {
    let query = query.to_lower()
    pane.entries.filter(entry => entry.name.to_lower().contains(query))
  })
  let cursor = if entries.any(entry => Some(entry.name) == pane.cursor) {
    pane.cursor
  } else {
    entries.get(0).map(entry => entry.name)
  }
  let selected = if pane.selected.is_empty() {
    pane.selected
  } else {
    Set::from_iter(
      entries
      .iter()
      .map(entry => entry.name)
      .filter(name => pane.selected.contains(name)),
    )
  }
  { ..pane, visible_entries: entries, cursor, selected, }
}

///|
fn Model::update_filter_focus(
  model : Model,
  idx : PaneSide,
  focused : Bool,
) -> (Model, Cmd) {
  let model = if focused {
    { ..model, active: idx, editing: true, }
  } else if model.active == idx {
    { ..model, editing: false, }
  } else {
    model
  }
  (model, @rabbita.none)
}
