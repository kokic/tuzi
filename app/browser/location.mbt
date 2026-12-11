///|
#derive(ToJson, @json.FromJson)
priv struct BrowserLocation {
  left : String
  right : String
  active : Int32
}

///|
fn Model::browser_location(model : Model) -> BrowserLocation {
  {
    left: model.panes.0.current.path.to_string(),
    right: model.panes.1.current.path.to_string(),
    active: model.active.index(),
  }
}

///|
fn read_browser_location() -> BrowserLocation? raise {
  guard read_local_storage(LocationStorageKey) is Some(value) else {
    return None
  }
  let location : BrowserLocation = @json.from_json(@json.parse(value))
  guard (location.active == 0 || location.active == 1) &&
    !location.left.is_empty() &&
    !location.right.is_empty() else {
    return None
  }
  Some(location)
}

///|
fn load_browser_location(
  base : Path,
  startup : @tuzi.StartupMode,
) -> BrowserLocation {
  let saved : BrowserLocation? = match startup {
    OpenDirectory => None
    RestoreHistory => read_browser_location() catch { _ => None }
  }
  saved.unwrap_or({
    left: base.to_string(),
    right: base.to_string(),
    active: 0,
  })
}

///|
fn Model::save_browser_location(model : Model) -> Cmd {
  save_local_storage(
    LocationStorageKey,
    ToJson::to_json(model.browser_location()).stringify(),
  )
}
