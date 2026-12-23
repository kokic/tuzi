///|
priv struct MarkdownLink {
  path : Path
  fragment : String?
}

///|
fn MarkdownContext::resolve_link(
  context : MarkdownContext,
  destination : String,
  links : Map[String, MarkdownLink],
) -> String {
  // Leave non-local destinations untouched for RUI's URL safety check.
  guard !destination.is_empty() && !destination.has_prefix("//") else {
    return destination
  }
  let (reference, fragment) = destination
    .split_once("#")
    .map_or((destination[:], None), pair => (pair.0, Some(pair.1.to_owned())))
  let (path, query) = reference
    .split_once("?")
    .map_or((reference, ""), pair => (pair.0, "&\{pair.1}"))
  let first_segment = path.split_once("/").map_or(path, pair => pair.0)
  guard !first_segment.contains(":") else { return destination }
  let decoded = @percent.decode(path) catch { _ => return destination }
  let target = if path.is_empty() {
    context.path
  } else if path.has_prefix("/") {
    Path(decoded)
  } else {
    context.path.dirname().resolve(Path("./\{decoded}")) catch {
      _ => return destination
    }
  }
  let href = if destination.has_prefix("#") {
    destination
  } else {
    target.file_url() + query + fragment.map_or("", fragment => "#" + fragment)
  }
  links[href] = { path: target, fragment, }
  href
}

///|
fn markdown_preview_attributes(
  links : Map[String, MarkdownLink],
  send : Emit[MarkdownMsg],
) -> @html.Attrs {
  @html.Attrs::build().on_click(event => {
    guard event.get_button() == 0 &&
      !event.get_ctrl_key() &&
      !event.get_meta_key() &&
      !event.get_shift_key() &&
      !event.get_alt_key() &&
      !event.get_default_prevented() else {
      return @rabbita.none
    }
    guard event.target().to_element() is Some(target) &&
      target.closest("a[href]") is Some(anchor) &&
      !(anchor.get_attribute("role") is Some("doc-noteref" | "doc-backlink")) &&
      anchor.get_attribute("href") is Some(href) &&
      links.get(href) is Some(link) else {
      return @rabbita.none
    }
    event.prevent_default()
    send(LinkClicked(link))
  })
}

///|
fn markdown_anchor_id(fragment : String?) -> String? {
  guard fragment is Some(fragment) else { return None }
  Some(@percent.decode(fragment)) catch {
    _ => None
  }
}

///|
fn MarkdownContext::scroll_to_anchor(
  context : MarkdownContext,
  state : MarkdownState,
) -> Cmd {
  guard state.view == Preview &&
    state.content is Loaded(_) &&
    state.anchor_id is Some(anchor_id) else {
    return @rabbita.none
  }
  @cmd.custom_cmd(kind=AfterRender, _ => {
    guard @dom.document().get_element_by_id(context.root_id).to_option()
      is Some(root) else {
      return
    }
    if anchor_id.is_empty() {
      root.scroll_into_view_with_options(block="start", container="nearest")
      return
    }
    for element in root.query_selector_all("[id]").iter() {
      if element.get_attribute("id") == Some(anchor_id) {
        element.scroll_into_view_with_options(
          block="start",
          container="nearest",
        )
        return
      }
    }
  })
}
