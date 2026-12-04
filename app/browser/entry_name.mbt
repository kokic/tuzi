///|
fn Entry::name_view(entry : Entry, color : String) -> Html {
  match entry.kind {
    Err(_) =>
      entry.name_container(color, [
        truncated_name_view(entry.name),
        @rui.badge(
          variant=Secondary,
          style=["margin-left: 0.5em", "flex: none"],
          "Type unavailable",
        ),
      ])
    Ok(SymbolicLink(target, target_kind)) =>
      entry.symbolic_link_name_view(
        color,
        target.to_string(),
        directory=target_kind.is_dir(),
      )
    Ok(UnresolvedLink(_)) => entry.unresolved_link_name_view(color)
    Ok(Directory) => entry.directory_name_view(color)
    _ => entry.file_name_view(color)
  }
}

///|
fn Entry::file_name_view(entry : Entry, color : String) -> Html {
  entry.name_container(color, [truncated_name_view(entry.name)])
}

///|
fn Entry::directory_name_view(entry : Entry, color : String) -> Html {
  entry.name_container(color, [
    truncated_name_view(entry.name),
    span(class="entry-name-suffix", "/"),
  ])
}

///|
fn Entry::symbolic_link_name_view(
  entry : Entry,
  color : String,
  target : String,
  directory~ : Bool,
) -> Html {
  entry.name_container(
    color,
    [
      link_name_view(entry.name),
      ..if directory {
        [span(class="entry-name-suffix", "/")]
      },
      link_arrow_view(),
      span(class="entry-link-target", target),
    ],
  )
}

///|
fn Entry::unresolved_link_name_view(entry : Entry, color : String) -> Html {
  entry.name_container(color, [
    link_name_view(entry.name),
    span(class="entry-name-note", "Target unavailable"),
  ])
}

///|
fn Entry::name_container(
  entry : Entry,
  color : String,
  children : Array[Html],
) -> Html {
  span(
    class="entry-title",
    style=entry_title_style(entry, color),
    [
      ..children,
      ..if entry.kind is Ok(_) && entry.marker is Err(_) {
        [span(class="entry-name-note", "Marker unavailable")]
      },
    ],
  )
}

///|
fn truncated_name_view(name : String) -> Html {
  span(class="entry-name-text", name)
}

///|
fn link_name_view(name : String) -> Html {
  span(class="entry-link-name", name)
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
