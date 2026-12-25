///|
fn GitState::view(
  self : GitState,
  path : Path,
  panel : GitPanel,
  page : Html,
  send : Emit[GitMsg],
  emit : Emit[Msg],
) -> Html {
  let back = send(GitBack)
  if self.step is (Rename(_, _) | Confirm(_)) && self.load_error is Some(error) {
    let retry = send(GitRefresh)
    return modal(
      "Git refresh failed",
      emit,
      back~,
      submit?=if panel.disabled { None } else { Some(retry) },
      [
        @rui.alert(variant=Destructive, [
          @rui.alert_description(task_output_view(error)),
        ]),
        dialog_confirm_footer_view(
          label=if panel.loading { "Refreshing…" } else { "Retry" },
          on_confirm=retry,
          disabled=panel.disabled,
        ),
      ],
    )
  }
  let stale = panel.info is Some(info) && !self.step.valid(info)
  let disabled = panel.disabled || panel.info is None || stale
  let error = if stale {
    "The Git target has changed. Return to the panel and select it again."
  } else if !panel.error.is_empty() {
    panel.error
  } else {
    self.error
  }
  let submit = send(GitSubmit)
  match self.step {
    Panel | Opening(_, _) | Submitting | ReviewRequired => page
    Rename(_, input) =>
      modal(
        "Rename branch",
        emit,
        back~,
        submit?=if disabled { None } else { Some(submit) },
        [
          dialog_input(
            "New branch name:",
            input,
            error,
            send.map(input => GitInput(input)),
            submit,
          ),
          dialog_confirm_footer_view(label="OK", on_confirm=submit, disabled~),
        ],
      )
    Confirm(confirm) =>
      destructive_confirm_dialog(
        "\{confirm.action}?",
        confirm.description,
        [("Target", confirm.target), ("Repository", path.dirname().to_string())],
        emit,
        submit,
        action=confirm.action,
        error~,
        disabled~,
        back~,
      )
  }
}

///|
fn git_info_content(panel : GitPanel, send : Emit[GitMsg]) -> Array[Html] {
  let disabled = panel.disabled
  let current = panel.info.map_or([], info => {
    guard info.available else { return [] }
    if info.current.is_empty() {
      [span("Detached HEAD")]
    } else {
      [
        ui_icon(SvgGitBranch),
        span(" "),
        span(style=git_ref_style, title=info.current, info.current),
      ]
    }
  })
  let output = git_output_view(panel)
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
            on_click=send(GitRefresh),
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
              git_toolbar(info, disabled, send),
              ..if panel.loading ||
                !panel.error.is_empty() ||
                panel.task is Some(_) {
                [output]
              },
              git_branch_list(info, disabled, send, remote=false),
              git_branch_list(info, disabled, send, remote=true),
              git_worktree_controls(info, disabled, send),
            ]
        },
      ],
    ),
  ]
}

///|
fn git_toolbar(
  info : @tuzi.GitInfo,
  disabled : Bool,
  send : Emit[GitMsg],
) -> Html {
  fn action(label : String, title : String, operation : GitOperation) -> Html {
    @rui.button(
      variant=Outline,
      size=Sm,
      disabled=disabled || (info.current.is_empty() && operation != Prune),
      title~,
      on_click=send(GitRun(operation)),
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
  target : String,
  disabled : Bool,
  normal : (GitOperation, String),
  force : (GitOperation, String),
  send : Emit[GitMsg],
) -> Array[Html] {
  fn button(label : String, action : (GitOperation, String)) -> Html {
    let (operation, title) = action
    @rui.button(
      variant=Ghost,
      size=Xs,
      disabled~,
      title~,
      attrs=@html.Attrs::build().aria_label(label + " " + target),
      on_click=send(GitRun(operation)),
      label,
    )
  }
  [button("Delete", normal), button("Force delete", force)]
}
