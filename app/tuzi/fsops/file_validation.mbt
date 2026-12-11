///|
pub fn validate_entry_name(name : String) -> Unit raise FileError {
  guard !name.is_empty() &&
    name != "." &&
    name != ".." &&
    !name.contains("/") &&
    !name.contains("\u0000") &&
    (
      !(@async.platform is Windows) ||
      (!name.contains("\\") && !name.contains(":"))
    ) else {
    raise InvalidName(name)
  }
}

///|
async fn validate_transfer(from : Path, to : Path) -> Unit {
  let source = canonical_entry_path(from)
  let destination = canonical_entry_path(to)
  let source_key = filesystem_path_key(source)
  for ancestor = destination {
    guard filesystem_path_key(ancestor) != source_key else {
      raise InvalidTarget(to)
    }
    let parent = ancestor.dirname()
    guard parent != ancestor else { break }
    continue parent
  }
}
