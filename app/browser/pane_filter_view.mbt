///|
fn Model::entry_details_view(model : Model, pane : Pane) -> Html {
  let info = pane
    .cursor_index()
    .map(index => pane.visible_entries[index])
    .map_or("", entry => "\{entry.name}  \{format_entry_meta(entry)}")

  let left = model.panes.0.current.visible_entries.length()
  let right = model.panes.1.current.visible_entries.length()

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

///|
fn pane_filter_view(
  idx : PaneSide,
  view_id : Int32,
  filter : String,
  emit : Emit[Msg],
) -> Html {
  let label = match idx {
    Left => "Filter left pane"
    Right => "Filter right pane"
  }
  let input_id = filter_input_id(idx, view_id)
  @rui.input_group(
    class="tuzi-filter-group",
    style=[
      "height: 24px", "min-height: 24px", "border: 0", "border-bottom: 1px solid var(--tuzi-divider-color)",
      "background: transparent", "--rui-control-shadow: none", "--rui-control-border: transparent",
      "--rui-input-group-height: 24px", "--rui-input-group-control-height: 24px",
    ],
    [
      @rui.input_group_addon(
        align=InputInlineStart,
        for_=input_id,
        @rui.ui_search_icon(),
      ),
      @rui.input_group_input(
        class="tuzi-filter-input",
        id=input_id,
        value=filter,
        placeholder="Search",
        title="\{label} (f)",
        on_input=emit.map(text => FilterChanged(idx, text)),
        attrs=@html.Attrs::build()
          .aria_label(label)
          .on_focus(_ => emit(FilterFocus(idx, true)))
          .on_blur(_ => emit(FilterFocus(idx, false))),
      ),
    ],
  )
}
