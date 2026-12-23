///|
fn session_preview_dialog(
  id : Int32,
  path : Path,
  emit : Emit[Msg],
) -> Val[Html] {
  file_preview_resource(path, text => @session.parse(text)).switch_by(
    by=status => if status is None { "loading" } else { "loaded" },
    status => {
      let content = match status {
        None => Val::constant(centered_loading_view("Loading session…"))
        Some(Err(error)) =>
          Val::constant(
            file_preview_error_view("Unable to preview session", error),
          )
        Some(Ok(document)) => session_scroller_view(id, document)
      }
      content.view(content => {
        modal(
          path.basename(),
          emit,
          size=Reading,
          [
            ..if status is Some(Ok(document)) &&
              !document.diagnostics.is_empty() {
              [
                @rui.alert(variant=Destructive, [
                  @rui.alert_title(
                    "\{document.diagnostics.length()} record issue(s)",
                  ),
                  @rui.alert_description(
                    "The readable history is shown. Jump to Top for line error details.",
                  ),
                ]),
              ]
            },
            div(
              style=[
                "flex: 1", "min-height: 0", "display: flex", "flex-direction: column",
              ],
              content,
            ),
            dialog_close_footer_view(),
          ],
        )
      })
    },
  )
}

///|
fn session_scroller_view(id : Int32, document : @session.Document) -> Val[Html] {
  let entries = session_conversation_entries(document.entries)
  let rows : Map[String, Html] = Map([])
  rows["header"] = session_header_view(document, entries.length())
  if !document.diagnostics.is_empty() {
    rows["diagnostics"] = session_diagnostics_view(document.diagnostics)
  }
  if entries.is_empty() {
    rows["empty"] = @rui.empty(
      @rui.empty_header([
        @rui.empty_title("No messages yet"),
        @rui.empty_description(
          "This session has no user or assistant messages to display.",
        ),
      ]),
    )
  }
  for index, entry in entries {
    rows["line-\{entry.line}"] = @rui.message_scroller_item(
      id="session-\{id}-line-\{entry.line}",
      scroll_anchor=index == entries.length() - 1,
      session_entry_view(entry),
    )
  }
  let content = @rui.message_scroller_content(
    style=[
      "gap: 1.25rem", "max-width: 76ch", "margin-inline: auto", "padding-bottom: 3rem",
    ],
    rows,
  )
  @rui.message_scroller(
    id="session-\{id}",
    style=["border: 1px solid var(--rui-border)", "user-select: text"],
    scope => {
      [
        @rui.message_scroller_viewport(
          scope~,
          attrs=@html.Attrs::build().aria_label("Session history"),
          style=["padding: 16px", "overflow-wrap: anywhere"],
          content,
        ),
        @rui.message_scroller_button(
          scope~,
          direction=ScrollStart,
          size=Sm,
          label="Jump to first message",
          "Top",
        ),
        @rui.message_scroller_button(
          scope~,
          direction=ScrollEnd,
          size=Sm,
          label="Jump to latest message",
          "Latest",
        ),
      ]
    },
  )
}

///|
fn session_header_view(
  document : @session.Document,
  message_count : Int32,
) -> Html {
  let agent = match document.agent {
    Pi => "pi"
  }
  div(
    style=[
      "display: flex", "align-items: center", "gap: 8px", "flex-wrap: wrap",
    ],
    [
      badge(variant=Secondary, agent),
      span(
        style=[
          "font-size: var(--tuzi-secondary-size)", "color: var(--rui-muted-foreground)",
        ],
        "\{message_count} messages",
      ),
    ],
  )
}

///|
fn session_diagnostics_view(diagnostics : Array[@session.Diagnostic]) -> Html {
  @rui.alert(variant=Destructive, [
    @rui.alert_title("\{diagnostics.length()} record issue(s)"),
    @rui.alert_description(
      diagnostics.map(issue => {
        p(style=["margin: 0"], "Line \{issue.line}: \{issue.message}")
      }),
    ),
  ])
}
