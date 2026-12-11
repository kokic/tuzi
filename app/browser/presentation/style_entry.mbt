///|
/// Resolve the filename foreground, including hidden entries and theme adaptation.
pub fn entry_foreground(entry : Entry, color : String) -> String {
  match color {
    "currentColor" if entry.name.has_prefix(".") =>
      "var(--tuzi-dot-folder-foreground)"
    "currentColor" => "var(--rui-foreground)"
    _ if color.has_prefix("var(") => color
    _ => entry_theme_color(color)
  }
}

///|
pub fn entry_title_style(entry : Entry, color : String) -> Array[String] {
  ["color: \{entry_foreground(entry, color)}"]
}

///|
fn entry_theme_color(color : String) -> String {
  "light-dark(oklch(from \{color} min(l, 0.48) c h / 1), oklch(from \{color} max(l, 0.75) c h / 1))"
}
