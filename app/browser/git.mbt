///|
fn git_dialog(
  path : Path,
  jobs : Val[TaskState],
  emit : Emit[Msg],
  information : (Val[Array[Html]]) -> Val[Html],
) -> Val[Html] {
  let (revision, bump) = @rabbita.create_variable(0)
  let refresh = bump(value => value + 1)
  let activity = jobs.map2(revision, (jobs, revision) => {
    let completed = jobs.items
      .iter()
      .find_first(task => task.is_git_for(path) && !task.status.is_active())
    let id = completed.map_or(-1, task => task.id)
    let task = latest_git_task(jobs.items, path)
    let busy = jobs.submitting() ||
      task.map_or(false, task => task.status.is_active())
    GitActivity::{ key: "\{jobs.session}:\{id}:\{revision}", task, busy, }
  })
  let (state, send) = @rabbita.create_state_with_input(
    input=activity,
    init=(_, _) => {
      (GitState::{ step: Panel, error: "", snapshot: None, }, @rabbita.none)
    },
    update=(state, activity, msg, send) => {
      state.update(path, activity, msg, send, emit, refresh)
    },
  )
  // Keep the disposable request on the view side. Updates can run before the
  // next render, so they check the snapshot key against the live job state.
  let pending = activity.switch_by(by=a => a.key, a => {
    git_info_loading(path, a.key, send)
  })
  let panel = state.map3(activity, pending, (state, activity, pending) => {
    let loading = pending || state.step is Opening
    let disabled = loading || state.step is Submitting || activity.busy
    let (info, error) = match state.snapshot {
      Some((_, Ok(info))) =>
        (Some(info), if state.step is Panel { state.error } else { "" })
      Some((_, Err(error))) if !pending => (None, error.message())
      _ => (None, "")
    }
    GitPanel::{ info, error, disabled, loading, task: activity.task, }
  })
  let page = information(panel.map(panel => git_info_content(panel, send)))
  state.view3(panel, page, (state, panel, page) => {
    state.view(path, panel, page, send, emit)
  })
}

///|
fn git_info_loading(
  path : Path,
  key : String,
  send : Emit[GitMsg],
) -> Val[Bool] {
  let (loading, _) = @rabbita.create_state_with_init(
    init=receive => {
      (
        true,
        request_api(
          "/api/git/info",
          body=ToJson::to_json(@tuzi.DirectoryRequest::{ path, }),
          receive,
        ),
      )
    },
    update=(_, result, _) => (false, send(GitLoaded(key, result))),
  )
  loading
}

///|
fn GitState::update(
  self : GitState,
  path : Path,
  activity : GitActivity,
  msg : GitMsg,
  send : Emit[GitMsg],
  emit : Emit[Msg],
  refresh : Cmd,
) -> (GitState, Cmd) {
  let unchanged = (self, @rabbita.none)
  match (self.step, msg) {
    (_, GitLoaded(key, result)) if key == activity.key =>
      return ({ ..self, snapshot: Some((key, result)), }, @rabbita.none)
    (Opening, GitWorktreeLoaded(target, result)) =>
      return match result {
        Ok(entry) => (self, emit(ShowInfo(target, entry)))
        Err(error) => self.show(Panel, error=error.message())
      }
    (Submitting, GitSubmitted(step, result)) =>
      return match result {
        Err(error) => self.show(step, error~)
        Ok(_) if activity.task.map_or(false, task => task.status.is_active()) =>
          self.show(Panel)
        Ok(_) => self.show(Panel, cmd=refresh)
      }
    (Rename(_, _) | Confirm(_), GitBack) => return self.show(Panel)
    (Rename(reference, _), GitInput(input)) =>
      return self.show(Rename(reference, input))
    _ => ()
  }
  guard !activity.busy else { return unchanged }
  if msg is GitRefresh && self.step is Panel {
    return self.show(Panel, cmd=refresh)
  }
  guard self.snapshot is Some((key, Ok(info))) &&
    key == activity.key &&
    self.step.valid(info) else {
    return unchanged
  }
  let operation = match (self.step, msg) {
    (Panel, GitWorktreeOpen(directory)) =>
      return self.open_worktree(info, directory, send)
    (Panel, GitRenameOpen(reference)) => {
      guard git_rename_target(info, reference) is Some(branch) else {
        return unchanged
      }
      return self.show(Rename(reference, branch.name))
    }
    (Panel, GitRun(operation)) =>
      match operation {
        Pull | Push if !info.current.is_empty() => operation
        Prune | PruneWorktrees => operation
        Switch(reference) if info.branches.any(branch => {
            branch.reference == reference && git_branch_can_switch(branch, info)
          }) => operation
        _ => {
          guard git_confirmation(info, operation) is Some(confirm) else {
            return unchanged
          }
          return self.show(Confirm(confirm))
        }
      }
    (Rename(reference, input), GitSubmit) => {
      guard !input.is_empty() else {
        return self.show(self.step, error="Name is required")
      }
      RenameBranch(reference, input)
    }
    (Confirm(confirm), GitSubmit) => confirm.operation
    _ => return unchanged
  }
  let restore = self.step
  let receive = send.map(result => GitSubmitted(restore, result))
  self.show(Submitting, cmd=emit(SubmitGit(path, operation, receive)))
}

///|
fn git_confirmation(
  info : @tuzi.GitInfo,
  operation : GitOperation,
) -> GitConfirmation? {
  let confirm = (action, target, description) => {
    Some(GitConfirmation::{ operation, action, target, description, })
  }
  match operation {
    DeleteBranch(reference) | ForceDeleteBranch(reference) => {
      guard info.branches
        .iter()
        .find_first(branch => {
          branch.reference == reference && git_branch_can_delete(branch, info)
        })
        is Some(branch) else {
        return None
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
      guard info.worktrees
        .iter()
        .find_first(tree => tree.path == target && tree.can_remove())
        is Some(worktree) else {
        return None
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
    Rebase(branch) | Squash(branch) | ForcePush(branch) if branch.is_empty() ||
      branch != info.current => None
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
      None
  }
}
