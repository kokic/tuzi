///|
#derive(Eq)
priv struct FileFilter {
  side : PaneSide?
  query : String
  cursor : Int32
}

///|
priv enum FileFilterMsg {
  Query(String)
  Show(PaneSide?)
  Move(Int32)
  Hover(Int32)
}

///|
#derive(Eq)
priv struct FilterMatch {
  entry : Entry
  highlight : (Int32, Int32)?
}

///|
#derive(Eq)
priv struct FilterGroup {
  side : PaneSide
  view_id : Int32
  path : Path
  matches : Array[FilterMatch]
}

///|
#derive(Eq)
priv enum FilterResults {
  Shared(FilterGroup)
  Split(FilterGroup, FilterGroup)
}

///|
fn Model::filter_groups(model : Model, query : String) -> FilterResults {
  let needle = query.to_lower()
  fn group(side : PaneSide) -> FilterGroup {
    let pane = model.pane_at(side)
    let matches = pane.entries.filter_map(entry => {
      if needle.is_empty() {
        Some(FilterMatch::{ entry, highlight: None, })
      } else {
        entry.name
        .to_lower()
        .find(needle)
        .map(start => {
          entry,
          highlight: Some((start, start + needle.length())),
        })
      }
    })
    { side, view_id: pane.id, path: pane.path, matches, }
  }
  if model.pane_at(Left).path == model.pane_at(Right).path {
    Shared(group(model.active))
  } else {
    Split(group(Left), group(Right))
  }
}

///|
fn FilterResults::visible(
  self : FilterResults,
  side : PaneSide?,
) -> Array[FilterGroup] {
  match (self, side) {
    (Shared(group), _) => [group]
    (Split(left, _), Some(Left)) => [left]
    (Split(_, right), Some(Right)) => [right]
    (Split(left, right), None) => [left, right]
  }
}

///|
fn FilterGroup::entry_ref(group : FilterGroup, entry : Entry) -> EntryRef {
  { pane: group.side, view_id: group.view_id, name: entry.name, }
}

///|
fn filter_target(
  groups : Array[FilterGroup],
  cursor : Int32,
) -> (FilterGroup, Entry)? {
  let mut index = cursor
  for group in groups {
    if group.matches.get(index) is Some(item) {
      return Some((group, item.entry))
    }
    index -= group.matches.length()
  }
  None
}

///|
fn FileFilter::update(
  state : FileFilter,
  msg : FileFilterMsg,
  _ : Emit[FileFilterMsg],
) -> (FileFilter, Cmd) {
  match msg {
    Query(query) => ({ ..state, query, cursor: 0, }, scroll_filter(0))
    Show(side) => ({ ..state, side, cursor: 0, }, scroll_filter(0))
    Move(cursor) => ({ ..state, cursor, }, scroll_filter(cursor))
    Hover(cursor) => ({ ..state, cursor, }, @rabbita.none)
  }
}
