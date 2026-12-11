///|
const LocationStorageKey : String = "tuzi.location"

///|
const BookmarkStorageKey : String = "tuzi.bookmarks"

///|
const ThemeStorageKey : String = "tuzi.theme"

///|
fn read_local_storage(key : String) -> String? raise {
  let value : @js.Value = @js.Error_::wrap(() => {
    let storage : @js.Value = @js.globalThis.get_with_string("localStorage")
    storage.apply_with_string("getItem", [key])
  })
  guard value.is_string() else { return None }
  Some(value.to_string())
}

///|
fn write_local_storage(key : String, value : String) -> Unit raise {
  @js.Error_::wrap(
    () => {
      let storage : @js.Value = @js.globalThis.get_with_string("localStorage")
      storage.apply_with_string("setItem", [key, value])
    },
    map_ok=_ => (),
  )
}

///|
fn save_local_storage(key : String, value : String) -> Cmd {
  @rabbita.effect(() => write_local_storage(key, value) catch { _ => () })
}
