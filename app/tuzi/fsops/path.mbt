///|
using @uniform_path {type Path}

///|
pub fn path_from_native(input : String) -> Path {
  guard @async.platform is Windows else { return Path(input) }
  Path::from_windows(input)
}

///|
/// Resolves the parent directory of `path` without following `path` itself,
/// so a link keeps its own location.
async fn canonical_entry_path(path : Path) -> Path {
  path_from_native(@async_fs.realpath(path.dirname().to_native())).join(
    Path("./\{path.basename()}"),
  )
}

///|
pub fn filesystem_path_key(path : Path) -> String {
  let text = path.to_string()
  guard @async.platform is Windows else { return text }
  text.to_lower()
}
