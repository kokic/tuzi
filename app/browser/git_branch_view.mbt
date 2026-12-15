///|
fn git_branch_list(
  id : Int32,
  info : @tuzi.GitInfo,
  disabled : Bool,
  emit : Emit[Msg],
  remote~ : Bool,
) -> Html {
  let branches = info.branches.filter(branch => branch.is_remote() == remote)
  div(class="tuzi-section", style=["padding-top: 10px", "gap: 6px"], [
    p(
      class="tuzi-section-title",
      if remote {
        "Remote branches"
      } else {
        "Branches"
      },
    ),
    if branches.is_empty() {
      p(
        class="tuzi-section-subtitle",
        if remote {
          "No remote branches"
        } else {
          "No local branches"
        },
      )
    } else {
      @rui.item_group(
        style=["--rui-item-group-gap: 4px"],
        Map::from_iter(
          branches
          .iter()
          .map(branch => {
            (
              branch.reference,
              git_branch_item(id, info, branch, disabled, emit),
            )
          }),
        ),
      )
    },
  ])
}

///|
fn git_branch_item(
  id : Int32,
  info : @tuzi.GitInfo,
  branch : @tuzi.GitBranch,
  disabled : Bool,
  emit : Emit[Msg],
) -> Html {
  let reference = branch.reference
  git_row(
    disabled=disabled || !git_branch_can_switch(branch, info),
    title=if branch.is_remote() {
      "git switch --track -- " + reference
    } else {
      git_branch_title("git switch --no-guess -- " + branch.name, branch, info)
    },
    on_click=emit(GitEvent(GitRun(id, Switch(reference)))),
    [
      span(class="tuzi-status-text", style=git_ref_style, branch.name),
      ..if git_branch_is_current(branch, info) {
        [badge(variant=Ghost, "current")]
      },
    ],
    if branch.is_remote() {
      []
    } else {
      [
        @rui.button(
          variant=Ghost,
          size=Xs,
          disabled~,
          title="git branch -m",
          on_click=emit(GitEvent(GitRenameOpen(id, reference))),
          "Rename",
        ),
        ..git_delete_buttons(
          id,
          "branch " + branch.name,
          disabled || !git_branch_can_delete(branch, info),
          (
            DeleteBranch(reference),
            git_branch_title("git branch -d", branch, info),
          ),
          (
            ForceDeleteBranch(reference),
            git_branch_title("git branch -D", branch, info),
          ),
          emit,
        ),
      ]
    },
  )
}
