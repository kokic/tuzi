///|
fn request_git_info(context : GitContext, emit : Emit[Msg]) -> Cmd {
  request_api(
    "/api/git/info",
    body=ToJson::to_json(@tuzi.DirectoryRequest::{ path: context.entry.path, }),
    result => {
      emit(
        GitEvent(GitLoaded(context.entry.id, context.panel.request_id, result)),
      )
    },
  )
}

///|
fn Model::update_git(
  model : Model,
  msg : GitMsg,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  match msg {
    GitRefresh(id) => model.refresh_git(id, emit)
    GitRun(id, operation) => model.run_git_operation(id, operation, emit)
    GitRenameOpen(id, reference) =>
      (model.open_git_rename(id, reference), @rabbita.none)
    GitWorktreeOpen(id, path) => model.open_git_worktree(id, path, emit)
    GitWorktreeLoaded(id, request_id, path, result) => {
      guard model.dialog is GitInfo(context) &&
        context.entry.id == id &&
        context.panel.request_id == request_id else {
        return (model, @rabbita.none)
      }
      match result {
        Ok(entry) =>
          model.open_info_dialog({ pane: model.active, path, entry, }, emit)
        Err(error) => {
          let panel = {
            ..context.panel,
            loading: false,
            error: error.message(),
          }
          ({ ..model, dialog: GitInfo({ ..context, panel, }), }, @rabbita.none)
        }
      }
    }
    GitLoaded(id, request_id, result) => {
      let dialog = match model.dialog {
        GitInfo(context) if context.entry.id == id &&
          context.panel.request_id == request_id =>
          GitInfo({ ..context, panel: context.panel.receive(result), })
        GitRenameInput(context~, reference~, input~) if context.entry.id == id &&
          context.panel.request_id == request_id =>
          GitRenameInput(
            context={ ..context, panel: context.panel.receive(result), },
            reference~,
            input~,
          )
        other => other
      }
      ({ ..model, dialog, }, @rabbita.none)
    }
  }
}

///|
fn Model::git_busy(model : Model, path : Path) -> Bool {
  model.jobs.submitting || model.git_running(path)
}

///|
fn Model::git_running(model : Model, path : Path) -> Bool {
  model.jobs.items.any(task => task.is_git_for(path) && task.status.is_active())
}

///|
/// The Git panel has finished loading and no Git task is pending for it.
fn Model::git_idle(model : Model, context : GitContext) -> Bool {
  !context.panel.loading && !model.git_busy(context.entry.path)
}

///|
fn removable_worktree(info : @tuzi.GitInfo, path : Path) -> @tuzi.GitWorktree? {
  info.worktrees
  .iter()
  .find_first(worktree => worktree.path == path && worktree.can_remove())
}

///|
/// Submits a Git task from a dialog opened over the Git panel. The panel is
/// shown while the task runs, and `restore` is reopened if submission fails.
fn Model::submit_git_dialog_task(
  model : Model,
  context : GitContext,
  operation : GitOperation,
  restore~ : Dialog,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let updated = { ..model, dialog: GitInfo(context), dialog_error: "", }
  updated
  .submit_tasks(
    [Git({ path: context.entry.path, operation, })],
    emit,
    context=GitDialog(
      dialog_revision=model.dialog_revision + 1,
      context~,
      restore~,
    ),
  )
  .unwrap_or((model, @rabbita.none))
}

///|
fn Model::run_git_operation(
  model : Model,
  id : Int32,
  operation : GitOperation,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard model.dialog is GitInfo(context) &&
    context.entry.id == id &&
    model.git_idle(context) &&
    context.panel.info is Some(info) &&
    info.available else {
    return (model, @rabbita.none)
  }
  let confirm = (action, target, description) => {
    let dialog = GitConfirm(
      context~,
      operation~,
      action~,
      target~,
      description~,
    )
    ({ ..model, dialog, dialog_error: "", }, @rabbita.none)
  }
  match operation {
    DeleteBranch(reference) | ForceDeleteBranch(reference) => {
      guard info.branches
        .iter()
        .find_first(branch => {
          branch.reference == reference && git_branch_can_delete(branch, info)
        })
        is Some(branch) else {
        return (model, @rabbita.none)
      }
      if operation is ForceDeleteBranch(_) {
        confirm(
          "Force delete local branch",
          branch.name,
          "Unmerged commits may be lost. Remote branches are not affected.",
        )
      } else {
        confirm(
          "Delete local branch",
          branch.name,
          "Git will refuse to delete an unmerged branch. Remote branches are not affected.",
        )
      }
    }
    RemoveWorktree(target) | ForceRemoveWorktree(target) => {
      guard removable_worktree(info, target) is Some(worktree) else {
        return (model, @rabbita.none)
      }
      let force = operation is ForceRemoveWorktree(_)
      confirm(
        if force {
          "Force delete worktree"
        } else {
          "Delete worktree"
        },
        target.to_string(),
        if worktree.prunable {
          "Remove the stale Git registration. The branch is kept."
        } else if force {
          "The directory, including uncommitted changes and untracked files, will be deleted. The branch is kept."
        } else {
          "Git will remove the directory only if the worktree is clean. The branch is kept."
        },
      )
    }
    Rebase(branch) =>
      confirm(
        "Rebase", branch, "Fetch origin and replay this branch on origin/main. Conflicts may require manual resolution.",
      )
    Squash(branch) =>
      confirm(
        "Squash", branch, "Replace the commits since this branch diverged from the default branch with one commit. This rewrites local history.",
      )
    ForcePush(branch) =>
      confirm(
        "Force push",
        branch,
        "Push to origin/\{branch} with --force-with-lease. This can overwrite remote history.",
      )
    Pull | Push | Prune | PruneWorktrees | Switch(_) | RenameBranch(_, _) =>
      model
      .submit_tasks([Git({ path: context.entry.path, operation, })], emit)
      .unwrap_or((model, @rabbita.none))
  }
}

///|
fn Model::refresh_git(
  model : Model,
  id : Int32,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard model.dialog is GitInfo(context) &&
    context.entry.id == id &&
    !model.git_running(context.entry.path) else {
    return (model, @rabbita.none)
  }
  let context = {
    ..context,
    panel: {
      ..context.panel,
      loading: true,
      request_id: context.panel.request_id + 1,
      error: "",
    },
  }
  ({ ..model, dialog: GitInfo(context), }, request_git_info(context, emit))
}
