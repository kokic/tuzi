///|
fn read_browser_theme() -> Theme? raise {
  guard read_local_storage(ThemeStorageKey) is Some(value) else { return None }
  match value {
    "light" => Some(Light)
    "dark" => Some(Dark)
    _ => None
  }
}

///|
fn save_browser_theme(theme : Theme) -> Cmd {
  save_local_storage(ThemeStorageKey, theme.to_string())
}
