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
          [ui_icon(SvgCommand), span("Command")],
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
          Light => [ui_icon(SvgThemeLight), span("Light")]
          Dark => [ui_icon(SvgThemeDark), span("Dark")]
        },
      ),
    ]),
  ])
}

///|
fn Model::status_view(model : Model, emit : Emit[Msg]) -> Html {
  let latest = model.jobs.items.get(0)
  let error = model.jobs.error()
  let (message, indicator) = match latest {
    _ if !error.is_empty() => (error, badge(variant=Destructive, "Error"))
    _ if model.jobs.submitting() =>
      (
        "Submitting operation…",
        @rui.spinner(label="Submitting", style=["flex-shrink: 0"]),
      )
    Some(task) => (task.summary(), task_indicator(task.status))
    None => ("Ready", ui_icon(SvgActivity))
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
        [indicator, span(class="tuzi-status-text", message)],
      ),
    ],
  )
}
