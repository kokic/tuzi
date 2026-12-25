///|
priv enum PaneMsg {
  ListLoaded(Array[ListingTarget], Path, Result[Array[Entry], RequestFailure])
  DirectoryCountsLoaded(
    Array[ListingTarget],
    Result[Map[String, Result[Int64, @tuzi.ApiFailure]], RequestFailure],
  )
  ReloadPane(PaneSide)
  GotoPath(PaneSide, Path)
  Activate(PaneSide)
  Click(PaneSide, Int32)
  DblClick(PaneSide, Int32)
}

///|
priv struct ListingTarget {
  pane : PaneSide
  view_id : Int32
  request_id : Int32
}

///|
#derive(Eq)
priv struct Pane {
  id : Int32
  path : Path
  cursor : String?
  request_id : Int32
  loading : ListingState
  refresh_pending : Bool
  entries : Array[Entry]
  selected : Set[String]
}

///|
#derive(Eq)
priv enum ListingState {
  Unloaded
  Loading
  Ready
  LoadFailed(String)
}

///|
fn Pane::initialize(path : Path, id~ : Int32 = 0) -> Pane {
  {
    id,
    path,
    cursor: None,
    request_id: 0,
    loading: Unloaded,
    refresh_pending: false,
    entries: [],
    selected: Set([]),
  }
}

///|
fn Pane::begin_loading(pane : Pane) -> Pane {
  {
    ..pane,
    request_id: pane.request_id + 1,
    loading: Loading,
    refresh_pending: false,
  }
}

///|
fn Pane::with_entries(
  pane : Pane,
  entries : Array[Entry],
  sort : SortMode,
) -> Pane {
  let entries = entries.copy()
  entries.sort_by((left, right) => sort.compare_entries(left, right))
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
  let updated = { ..pane, entries, cursor, selected, }
  guard updated.cursor != pane.cursor else { return updated }
  guard pane.cursor_index() is Some(index) else { return updated }
  let names = Set::from_iter(entries.iter().map(entry => entry.name))
  guard pane.entries[index + 1:]
    .iter()
    .concat(pane.entries[:index].rev_iter())
    .find_first(entry => names.contains(entry.name))
    is Some(entry) else {
    return updated
  }
  { ..updated, cursor: Some(entry.name), }
}
