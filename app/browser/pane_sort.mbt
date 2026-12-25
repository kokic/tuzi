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
    ..stack.map_views(pane => pane.with_entries(pane.entries, sort)),
    sort,
  })
}
