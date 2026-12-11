///|
fn decode_bookmarks(value : String) -> Array[Path] raise {
  let saved : Array[String] = @json.from_json(@json.parse(value))
  let bookmarks : Array[Path] = []
  for value in saved {
    if !value.is_empty() {
      let path = Path(value)
      if !bookmarks.contains(path) {
        bookmarks.push(path)
      }
    }
  }
  bookmarks
}

///|
fn load_bookmarks() -> Array[Path] raise {
  guard read_local_storage(BookmarkStorageKey) is Some(value) else { return [] }
  decode_bookmarks(value)
}

///|
fn save_bookmarks(
  bookmarks : Array[Path],
  emit : Emit[Msg],
  added? : Path,
) -> Cmd {
  let value = ToJson::to_json(bookmarks).stringify()
  @cmd.attempt(
    result => {
      match result {
        Ok(_) =>
          added.map_or(@rabbita.none, path => {
            emit(
              Toast(
                "Directory bookmarked",
                Some(path.to_string()),
                @rui.ToastSuccess,
              ),
            )
          })
        Err(_) =>
          emit(
            Toast(
              "Could not save bookmarks",
              Some("Changes are available in this session only."),
              @rui.ToastDestructive,
            ),
          )
      }
    },
    () => write_local_storage(BookmarkStorageKey, value),
  )
}
