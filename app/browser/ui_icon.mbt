///|
#warnings("-alert_xss_vulnerable")
fn ui_icon(svg : String) -> Html {
  span(
    style=["display: inline-flex", "flex-shrink: 0", "vertical-align: middle"],
    attrs=@html.Attrs::build().aria_hidden("true").inner_html(svg),
    @html.nothing,
  )
}

///|
const SvgHistory : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M4.2 12a7.8 7.8 0 1 0 2.2-5.4L4 9"/><path d="M4 4.8V9h4.2"/><path d="M12 7.8V12l2.8 1.8"/></svg>

///|
const SvgBookmark : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M6.5 4h7.5a3.5 3.5 0 0 1 3.5 3.5V20l-5.5-3.6L6.5 20V4Z" fill="currentColor" fill-opacity="0.08" stroke="none"/><path d="M6.5 4h7.5a3.5 3.5 0 0 1 3.5 3.5V20l-5.5-3.6L6.5 20V4Z"/></svg>

///|
const SvgGoto : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M4.5 18.5v-2a6 6 0 0 1 6-6h9"/><path d="M15.5 6.5L19.5 10.5L15.5 14.5"/></svg>

///|
const SvgThemeLight : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><circle cx="12" cy="12" r="4"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4"/></svg>

///|
const SvgThemeDark : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M19.5 14.2A7.8 7.8 0 0 1 9.8 4.5a7.8 7.8 0 1 0 9.7 9.7Z" fill="currentColor" fill-opacity="0.08" stroke="none"/><path d="M19.5 14.2A7.8 7.8 0 0 1 9.8 4.5a7.8 7.8 0 1 0 9.7 9.7Z"/></svg>

///|
const SvgPreview : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M2.8 12s3.4-6 9.2-6 9.2 6 9.2 6-3.4 6-9.2 6-9.2-6-9.2-6Z"/><circle cx="12" cy="12" r="2.6"/></svg>

///|
const SvgCode : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M8.5 7.5L4 12l4.5 4.5"/><path d="M15.5 7.5L20 12l-4.5 4.5"/><path d="M13.5 5.5l-3 13"/></svg>

///|
const SvgCommand : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><rect x="3.5" y="4.5" width="17" height="15" rx="1.5"/><path d="M13.8 8.2L10.2 15.8"/></svg>

///|
const SvgActivity : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><path d="M3.5 12h3.5l2.3-5.8 4.4 11.6 2.3-5.8h4.5"/></svg>

///|
const SvgGitBranch : String =
  #|<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" width="1em" height="1em"><circle cx="7" cy="6.5" r="2.2"/><circle cx="7" cy="17.5" r="2.2"/><circle cx="17" cy="9.5" r="2.2"/><path d="M7 8.7v6.6"/><path d="M17 11.7a5 5 0 0 1-5 5H9.2"/></svg>
