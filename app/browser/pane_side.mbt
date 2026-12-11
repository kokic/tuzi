///|
#derive(Eq)
priv enum PaneSide {
  Left
  Right
}

///|
fn PaneSide::other(self : PaneSide) -> PaneSide {
  match self {
    Left => Right
    Right => Left
  }
}

///|
fn PaneSide::index(self : PaneSide) -> Int32 {
  match self {
    Left => 0
    Right => 1
  }
}

///|
fn Model::stack_at(model : Model, idx : PaneSide) -> PaneStack {
  match idx {
    Left => model.panes.0
    Right => model.panes.1
  }
}

///|
fn Model::pane_at(model : Model, idx : PaneSide) -> Pane {
  model.stack_at(idx).current
}

///|
fn Model::map_stack(
  model : Model,
  idx : PaneSide,
  update : (PaneStack) -> PaneStack,
) -> Model {
  {
    ..model,
    panes: match idx {
      Left => (update(model.panes.0), model.panes.1)
      Right => (model.panes.0, update(model.panes.1))
    },
  }
}

///|
fn set_pane(
  panes : (PaneStack, PaneStack),
  idx : PaneSide,
  pane : Pane,
) -> (PaneStack, PaneStack) {
  match idx {
    Left => ({ ..panes.0, current: pane, }, panes.1)
    Right => (panes.0, { ..panes.1, current: pane, })
  }
}
