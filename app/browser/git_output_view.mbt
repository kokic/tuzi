///|
fn git_output_view(panel : GitPanel) -> Html {
  fn failure(message : String) -> Html {
    @rui.alert(variant=Destructive, [
      @rui.alert_title("Git error"),
      @rui.alert_description(task_output_view(message)),
    ])
  }
  guard panel.error.is_empty() else { return failure(panel.error) }
  let title = if panel.loading {
    "Loading Git information…"
  } else {
    "Output"
  }
  let (label, output, pending) = match panel.task.map(task => task.status) {
    Some(Failed(error)) => return failure(error.message)
    Some(Running) => ("Git operation running…", "Running…", true)
    Some(Queued) => ("Git operation queued…", "Queued…", panel.loading)
    Some(Completed(output)) => (title, "Completed.\n" + output, panel.loading)
    None => (title, "Git output will appear here.", panel.loading)
  }
  div(style=["display: grid", "gap: 8px", "min-width: 0"], [
    div(
      style=[
        "display: flex", "align-items: center", "gap: 8px", "min-width: 0", "min-height: 24px",
        "font-size: var(--tuzi-code-size)",
      ],
      attrs=@html.Attrs::build().role("status").aria_live("polite"),
      [
        ..if pending {
          [@rui.spinner(label~, style=["flex-shrink: 0"])]
        },
        span(class="tuzi-status-text", title=label, label),
      ],
    ),
    task_output_view(output, label="Git output"),
  ])
}
