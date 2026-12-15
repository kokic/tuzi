///|
fn git_worktree_controls(
  id : Int32,
  info : @tuzi.GitInfo,
  disabled : Bool,
  emit : Emit[Msg],
) -> Html {
  div(class="tuzi-section", style=["padding-top: 12px", "gap: 8px"], [
    div(class="tuzi-section-header", [
      p(class="tuzi-section-title", "Worktrees"),
      span(
        class="tuzi-status-text tuzi-section-subtitle",
        "\{info.worktrees.length()} registered",
      ),
      @rui.button(
        variant=Ghost,
        size=Sm,
        disabled~,
        title="git worktree prune",
        on_click=emit(GitEvent(GitRun(id, PruneWorktrees))),
        "Prune stale",
      ),
    ]),
    @rui.item_group(
      style=["--rui-item-group-gap: 6px"],
      Map::from_iter(
        info.worktrees
        .iter()
        .map(worktree => {
          (
            worktree.path.to_string(),
            git_worktree_item(id, worktree, disabled, emit),
          )
        }),
      ),
    ),
  ])
}

///|
fn git_worktree_item(
  id : Int32,
  worktree : @tuzi.GitWorktree,
  disabled : Bool,
  emit : Emit[Msg],
) -> Html {
  let path = worktree.path
  let branch = git_worktree_branch_label(worktree)
  let title = git_worktree_remove_title(worktree)
  git_row(
    disabled=disabled || worktree.current || worktree.bare || worktree.prunable,
    title="\{branch}\n\{path}",
    on_click=emit(GitEvent(GitWorktreeOpen(id, path))),
    [
      span(class="tuzi-status-text", style=git_ref_style, branch),
      ..git_worktree_badges(worktree),
      span(
        class="tuzi-status-text",
        style=[
          ..git_ref_style, "flex-basis: 100%", "text-align: left", "color: var(--rui-muted-foreground)",
        ],
        title=path.to_string(),
        path.to_string(),
      ),
    ],
    git_delete_buttons(
      id,
      "worktree \{path}",
      disabled || !worktree.can_remove(),
      (RemoveWorktree(path), title),
      (
        ForceRemoveWorktree(path),
        if worktree.can_remove() {
          "git worktree remove --force"
        } else {
          title
        },
      ),
      emit,
    ),
  )
}

///|
fn git_worktree_badges(worktree : @tuzi.GitWorktree) -> Array[Html] {
  let badges : Array[Html] = []
  if worktree.main {
    badges.push(badge(variant=Ghost, "main"))
  }
  if worktree.current {
    badges.push(badge(variant=Ghost, "current"))
  }
  if worktree.bare {
    badges.push(badge(variant=Ghost, "bare"))
  }
  if worktree.locked {
    badges.push(badge(variant=Destructive, "locked"))
  }
  if worktree.prunable {
    badges.push(badge(variant=Ghost, "missing"))
  }
  badges
}

///|
fn git_worktree_branch_label(worktree : @tuzi.GitWorktree) -> String {
  match worktree.branch_name() {
    Some(name) => name
    None =>
      if worktree.detached {
        "detached at " + worktree.short_head()
      } else {
        "none"
      }
  }
}

///|
fn git_worktree_remove_title(worktree : @tuzi.GitWorktree) -> String {
  guard !worktree.can_remove() else {
    return if worktree.prunable {
      "git worktree remove (forgets a worktree whose directory is already gone)"
    } else {
      "git worktree remove"
    }
  }
  if worktree.main {
    "The main worktree cannot be removed"
  } else if worktree.current {
    "This is the worktree the dialog was opened from"
  } else if worktree.bare {
    "A bare repository has no working tree to remove"
  } else {
    "Unlock the worktree first (git worktree unlock)"
  }
}
