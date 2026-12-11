///|
/// Returns a lowercase type suffix including the leading dot, or an empty string.
/// Dotfiles such as `.md` use their whole name as the suffix; `.` and `..` do not.
pub fn file_type_suffix(name : String) -> String {
  guard name != "." && name != ".." else { return "" }
  guard name.rev_find(".") is Some(dot) else { return "" }
  name[dot:].to_owned().to_lower()
}
