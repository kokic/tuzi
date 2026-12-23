///|
fn Model::toolbar_view(model : Model, emit : Emit[Msg]) -> Html {
  let sel = model.pane_at(model.active).selected.length()
  div(id="bar", class="tuzi-toolbar", [
    div(
      class="tuzi-toolbar-group tuzi-toolbar-group-start",
      [
        @rui.button(variant=Ghost, size=Sm, on_click=emit(HelpOpen), "Help"),
        ..if sel > 0 {
          [
            @rui.badge(
              variant=Secondary,
              class="tuzi-toolbar-selection",
              "\{sel} selected",
            ),
          ]
        },
        @rui.button(
          variant=Ghost,
          size=Sm,
          on_click=@dialog.show(CommandDialogId),
          "Command",
        ),
        model.status_view(emit),
      ],
    ),
    div(class="tuzi-toolbar-group tuzi-toolbar-group-end", [
      model.entry_details_view(model.pane_at(model.active)),
      @rui.button(
        variant=Ghost,
        size=Sm,
        title="Toggle light / dark theme",
        on_click=emit(ThemeToggle),
        match model.theme {
          Light => [sun_icon(), span("Light")]
          Dark => [moon_icon(), span("Dark")]
        },
      ),
    ]),
  ])
}

///|
fn sun_icon() -> Html {
  @rui.ui_icon(
    "M8 1.5v1.5M8 13v1.5M1.5 8H3M13 8h1.5M3.4 3.4l1.1 1.1M11.5 11.5l1.1 1.1M12.6 3.4l-1.1 1.1M4.5 11.5l-1.1 1.1M11 8a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z",
    view_box="0 0 16 16",
    size="0.875rem",
    stroke_width=1,
  )
}

///|
fn moon_icon() -> Html {
  @rui.ui_icon(
    "M13.5 9.2A5.5 5.5 0 0 1 6.8 2.5a5.5 5.5 0 1 0 6.7 6.7Z",
    view_box="0 0 16 16",
    size="0.875rem",
    stroke_width=1,
  )
}

///|
fn Model::status_view(model : Model, emit : Emit[Msg]) -> Html {
  let latest = model.jobs.items.get(0)
  let error = model.jobs.error()
  let (message, indicator) : (String, Html?) = match () {
    _ if !error.is_empty() => (error, Some(badge(variant=Destructive, "Error")))
    _ if model.jobs.submitting() =>
      (
        "Submitting operation…",
        Some(@rui.spinner(label="Submitting", style=["flex-shrink: 0"])),
      )
    _ =>
      latest.map_or(("Ready", None), task => {
        (task.summary(), Some(task_indicator(task.status)))
      })
  }
  div(
    id="status",
    class="tuzi-status",
    attrs=@html.Attrs::build().aria_label("Activity").aria_live("polite"),
    [
      @rui.button(
        variant=Ghost,
        size=Sm,
        style=["min-width: 0", "max-width: 100%", "justify-content: flex-start"],
        title="View activity history",
        on_click=emit(ActivityOpen),
        [
          ..indicator.map_or([], icon => [icon]),
          span(class="tuzi-status-text", message),
        ],
      ),
    ],
  )
}
