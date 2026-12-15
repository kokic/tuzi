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
  let id = context.entry.id
  let panel = context.panel
  let disabled = panel.loading ||
    submitting ||
    task.map_or(false, task => task.status.is_active())
  let current = panel.info.map_or([], info => {
    guard info.available else { return [] }
    if info.current.is_empty() {
      [span("Detached HEAD")]
    } else {
      [
        span("Current branch: "),
        span(style=git_ref_style, title=info.current, info.current),
      ]
    }
  })
  let output = git_output_view(panel, task)
  [
    div(
      class="tuzi-section",
      style=["margin-top: 16px", "padding-top: 12px", "gap: 10px"],
      [
        div(class="tuzi-section-header", [
          p(class="tuzi-section-title", "Git"),
          span(class="tuzi-status-text tuzi-section-subtitle", current),
          @rui.button(
            variant=Ghost,
            size=Sm,
            disabled~,
            title="Reload branch information",
            on_click=emit(GitEvent(GitRefresh(id))),
            "Refresh",
          ),
        ]),
        ..match panel.info {
          None => [output]
          Some(info) if !info.available =>
            [
              @rui.alert([
                @rui.alert_title("Git unavailable"),
                @rui.alert_description("Install Git to enable more features"),
              ]),
              output,
            ]
          Some(info) =>
            [
              git_toolbar(id, info, disabled, emit),
              ..if panel.loading || !panel.error.is_empty() || task is Some(_) {
                [output]
              },
              git_branch_list(id, info, disabled, emit, remote=false),
              git_branch_list(id, info, disabled, emit, remote=true),
              git_worktree_controls(id, info, disabled, emit),
            ]
        },
      ],
    ),
  ]
}

///|
fn git_toolbar(
  id : Int32,
  info : @tuzi.GitInfo,
  disabled : Bool,
  emit : Emit[Msg],
) -> Html {
  fn action(label : String, title : String, operation : GitOperation) -> Html {
    @rui.button(
      variant=Outline,
      size=Sm,
      disabled=disabled || (info.current.is_empty() && operation != Prune),
      title~,
      on_click=emit(GitEvent(GitRun(id, operation))),
      label,
    )
  }
  let group = ["display: flex", "flex-wrap: wrap", "gap: 4px"]
  div(style=group, [
    div(style=group, [
      action(
        "Pull",
        "Pull from the configured upstream (fast-forward only)",
        Pull,
      ),
      action("Push", "Push to the configured remote", Push),
      action("Prune", "git remote prune origin", Prune),
    ]),
    div(style=[..group, "margin-left: auto", "justify-content: flex-end"], [
      action(
        "Rebase",
        "git fetch origin && git rebase origin/main",
        Rebase(info.current),
      ),
      action(
        "Squash",
        "Squash commits on the current branch",
        Squash(info.current),
      ),
      action(
        "Force",
        "Push only the current branch to the same name on origin with --force-with-lease",
        ForcePush(info.current),
      ),
    ]),
  ])
}

///|
let git_ref_style : Array[String] = [
  "font-family: var(--tuzi-font-mono)", "font-size: var(--tuzi-caption-size)",
]

///|
fn git_row(
  disabled~ : Bool,
  title~ : String,
  on_click~ : Cmd,
  content : Array[Html],
  actions : Array[Html],
) -> Html {
  @rui.item(
    variant=ItemDefault,
    attrs=@html.Attrs::build().role("listitem"),
    style=["flex-wrap: wrap", "gap: 4px", "padding: 2px", "min-width: 0"],
    [
      @rui.button(
        variant=Ghost,
        size=Sm,
        disabled~,
        title~,
        on_click~,
        style=[
          "flex: 1 1 130px", "min-width: 0", "height: auto", "justify-content: flex-start",
          "flex-wrap: wrap", "padding: 6px 8px", "font-family: var(--tuzi-font-ui)",
        ],
        content,
      ),
      @rui.item_actions(
        style=[
          "margin-left: auto", "max-width: 100%", "flex-wrap: wrap", "justify-content: flex-end",
          "gap: 4px",
        ],
        actions,
      ),
    ],
  )
}

///|
fn git_delete_buttons(
  id : Int32,
  target : String,
  disabled : Bool,
  normal : (GitOperation, String),
  force : (GitOperation, String),
  emit : Emit[Msg],
) -> Array[Html] {
  fn button(label : String, action : (GitOperation, String)) -> Html {
    let (operation, title) = action
    @rui.button(
      variant=Ghost,
      size=Xs,
      disabled~,
      title~,
      attrs=@html.Attrs::build().aria_label(label + " " + target),
      on_click=emit(GitEvent(GitRun(id, operation))),
      label,
    )
  }
  [button("Delete", normal), button("Force delete", force)]
}
