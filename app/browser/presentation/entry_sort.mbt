///|
using @tuzi {type Entry, type EntryAppearance}

///|
#derive(Eq)
pub(all) enum SortMode {
  NameAscending
  NameDescending
  SizeDescending
  SizeAscending
  TimeDescending
  TimeAscending
}

///|
pub extend SortMode with Eq::{equal, not_equal}

///|
/// The shared ordering for the sort menu and keyboard cycling.
pub fn SortMode::all() -> Array[SortMode] {
  [
    NameAscending,
    NameDescending,
    SizeDescending,
    SizeAscending,
    TimeDescending,
    TimeAscending,
  ]
}

///|
pub fn SortMode::next(self : SortMode) -> SortMode {
  let modes = SortMode::all()
  let index = modes.search(self).unwrap()
  modes[(index + 1) % modes.length()]
}

///|
pub fn SortMode::compare_entries(
  sort : SortMode,
  left : Entry,
  right : Entry,
) -> Int32 {
  guard left.is_dir() == right.is_dir() else {
    guard left.is_dir() else { return 1 }
    return -1
  }
  match sort {
    NameAscending => compare_entry_names(left.name, right.name)
    NameDescending => compare_entry_names(right.name, left.name)
    SizeDescending =>
      right.size.unwrap_or(None).compare(left.size.unwrap_or(None))
    SizeAscending =>
      left.size.unwrap_or(None).compare(right.size.unwrap_or(None))
    TimeDescending => right.mtime.to_option().compare(left.mtime.to_option())
    TimeAscending => left.mtime.to_option().compare(right.mtime.to_option())
  }
}

///|
fn compare_entry_names(left : String, right : String) -> Int32 {
  let order = left.compare_ignore_ascii_case(right)
  if order == 0 {
    left.lexical_compare(right)
  } else {
    order
  }
}
