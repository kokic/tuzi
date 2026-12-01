///|
#cfg(not(platform="windows"))
async fn remove_path(full : Path) -> Unit {
  @async_fs.remove(full.to_string(), recursive=true)
}
