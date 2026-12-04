///|
fn git_info_dialog(
  context : GitContext,
  jobs : TaskState,
  emit : Emit[Msg],
  error~ : String = "",
) -> Html {
  let content = git_info_content(
    context,
    latest_git_task(jobs.items, context.entry.path),
    jobs.submitting,
    emit,
  )
  context.entry.dialog(content, emit, tall=true, error~)
}

///|
fn git_info_content(
  context : GitContext,
  task : Task?,
  submitting : Bool,
  emit : Emit[Msg],
) -> Array[Html] {
  let panel = context.panel
  let busy = submitting || task.map_or(false, task => task.status.is_active())
  let disabled = panel.loading || busy
  let current = panel.info.map_or("", info => {
    guard info.available else { return "" }
    if info.current.is_empty() {
      "Detached HEAD"
    } else {
      info.current
    }
  })
  [
    div(
      class="tuzi-section",
      style=["margin-top: 16px", "padding-top: 16px", "gap: 12px"],
      [
        div(class="tuzi-section-header", [
          p(class="tuzi-section-title", "Git"),
          span(
            class="tuzi-status-text tuzi-section-subtitle",
            title=current,
            current,
          ),
          @rui.button(
            variant=Ghost,
            size=Sm,
            disabled~,
            title="Reload branch information",
            on_click=emit(GitEvent(GitRefresh(context.entry.id))),
            "Refresh",
          ),
        ]),
        ..panel.info.map_or([], info => {
          guard info.available else {
            return [
              @rui.alert([
                @rui.alert_title("Git unavailable"),
                @rui.alert_description("Install Git to enable more features"),
              ]),
            ]
          }
          [
            git_branch_controls(context, panel, info, busy, emit),
            git_worktree_controls(context, panel, info, busy, emit),
          ]
        }),
        git_output_view(panel, task),
      ],
    ),
  ]
}
