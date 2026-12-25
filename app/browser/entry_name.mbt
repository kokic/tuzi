///|
fn Entry::name_view(
  entry : Entry,
  color : String,
  highlight? : (Int32, Int32),
) -> Html {
  let name = entry.name
  let label = match highlight {
    None => @html.text(name)
    Some((start, end)) =>
      fragment([
        @html.text(name[:start].to_owned()),
        @html.strong(name[start:end].to_owned()),
        @html.text(name[end:].to_owned()),
      ])
  }
  let text = span(class="entry-name-text", label)
  let suffix = span("/")
  let children = match entry.kind {
    Err(_) =>
      [
        text,
        @rui.badge(
          variant=Secondary,
          style=["margin-left: 0.5em", "flex: none"],
          "Type unavailable",
        ),
      ]
    Ok(SymbolicLink(target, target_kind)) =>
      [
        text,
        ..if target_kind.is_dir() {
          [suffix]
        } else {
          []
        },
        link_arrow_view(),
        span(target.to_string()),
      ]
    Ok(UnresolvedLink(_)) =>
      [text, span(class="entry-name-note", "Target unavailable")]
    Ok(Directory) => [text, suffix]
    _ => [text]
  }
  if entry.kind is Ok(_) && entry.marker is Err(_) {
    children.push(span(class="entry-name-note", "Marker unavailable"))
  }
  span(class="entry-title", style=entry_title_style(entry, color), children)
}

///|
#warnings("-alert_xss_vulnerable")
fn link_arrow_view() -> Html {
  span(
    class="entry-link-arrow",
    attrs=@html.Attrs::build().inner_html(SvgRightArrow),
    @html.nothing,
  )
}

///|
const SvgRightArrow : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" width="1em" height="1em" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M18 8L22 12L18 16"/><path d="M2 12H22"/></svg>
