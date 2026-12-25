///|
fn Model::entry_details_view(model : Model, pane : Pane) -> Html {
  let info = pane
    .cursor_entry()
    .map_or("", entry => "\{entry.name}  \{format_entry_meta(entry)}")

  let left = model.panes.0.current.entries.length()
  let right = model.panes.1.current.entries.length()

  div(
    class="entry-details",
    [
      div(class="tuzi-entry-counts", [
        span(
          class=if model.active == Left {
            "tuzi-count is-active"
          } else {
            "tuzi-count"
          },
          "\{left}",
        ),
        span("·"),
        span(
          class=if model.active == Right {
            "tuzi-count is-active"
          } else {
            "tuzi-count"
          },
          "\{right}",
        ),
        span("items"),
      ]),
      ..if !info.is_empty() {
        [
          span(class="tuzi-status-text tuzi-entry-summary", title=info, [
            span(class="tuzi-entry-separator", "·"),
            span(class="tuzi-entry-summary-text", info),
          ]),
        ]
      },
    ],
  )
}
