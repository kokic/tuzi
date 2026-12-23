///|
fn git_dialog(
  path : Path,
  jobs : Val[TaskState],
  emit : Emit[Msg],
  information : (Val[Array[Html]], Val[Bool]) -> Val[Html],
) -> Val[Html] {
  let (state, send) = @rabbita.create_state_with_input(
    input=jobs,
    init=(_, _) => {
      (
        GitState::{
          step: Panel,
          error: "",
          revision: 0,
          snapshot: None,
          load_error: None,
        },
        @rabbita.none,
      )
    },
    update=(state, jobs, msg, send) => {
      let (next, command) = state.update(
        path,
        state.activity(path, jobs),
        msg,
        send,
        emit,
      )
      let editing = state.step is (Rename(_, _) | Confirm(_))
      let next_editing = next.step is (Rename(_, _) | Confirm(_))
      if editing != next_editing ||
        (editing && state.load_error != next.load_error) {
        (next, @rabbita.batch([command, focus_dialog_page()]))
      } else {
        (next, command)
      }
    },
  )
  let activity = state.map2(jobs, (state, jobs) => state.activity(path, jobs))
  // Keep the disposable request on the view side. Updates can run before the
  // next render, so they check the snapshot key against the live job state.
  let pending = activity.switch_by(by=a => a.key, a => {
    git_info_loading(path, a.key, send)
  })
  let panel = state.map3(activity, pending, (state, activity, pending) => {
    let loading = pending || activity.awaiting || state.step is Opening(_, _)
    let disabled = loading || state.step is Submitting || activity.busy
    let (info, error) = match state.load_error {
      _ if state.step is ReviewRequired => (None, state.error)
      Some(message) => (None, if pending { "" } else { message })
      None =>
        (
          state.snapshot.map(snapshot => snapshot.1),
          if state.step is Panel {
            state.error
          } else {
            ""
          },
        )
    }
    GitPanel::{ info, error, disabled, loading, task: activity.task, }
  })
  let page = information(
    panel.map(panel => git_info_content(panel, send)),
    state.map2(jobs, (state, jobs) => {
      state.step is Opening(_, _) || jobs.submitting()
    }),
  )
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
) -> (GitState, Cmd) {
  let unchanged = (self, @rabbita.none)
  match (self.step, msg) {
    (_, GitLoaded(key, result)) if key == activity.key =>
      return match result {
        Ok(info) =>
          (
            { ..self, snapshot: Some((key, info)), load_error: None, },
            @rabbita.none,
          )
        Err(error) =>
          ({ ..self, load_error: Some(error.message()), }, @rabbita.none)
      }
    (Opening(target, key), GitWorktreeLoaded(result)) => {
      guard !activity.busy && activity.key == key else {
        return self.show(Panel)
      }
      return match result {
        Ok(entry) => (self, emit(ShowInfo(target, entry)))
        Err(error) => self.show(Panel, error=error.message())
      }
    }
    (Submitting, GitSubmitted(step, result)) =>
      return match result {
        Rejected(error) => self.show(step, error~)
        Unconfirmed(error) => self.show(ReviewRequired, error~)
        Accepted(_) => self.show(Panel)
      }
    (Rename(_, _) | Confirm(_), GitBack) => return self.show(Panel)
    (Rename(reference, _), GitInput(input)) =>
      return self.show(Rename(reference, input))
    _ => ()
  }
  guard !activity.busy else { return unchanged }
  if msg is GitRefresh && self.step is ReviewRequired {
    return self.refresh(Panel)
  }
  if msg is GitRefresh && (self.step is Panel || self.load_error is Some(_)) {
    return self.refresh(self.step)
  }
  guard self.load_error is None &&
    self.snapshot is Some((key, info)) &&
    key == activity.key &&
    self.step.valid(info) else {
    return unchanged
  }
  let operation = match (self.step, msg) {
    (Panel, GitWorktreeOpen(directory)) => {
      guard info.worktrees.any(tree => {
        tree.path == directory && git_worktree_can_open(tree)
      }) else {
        return unchanged
      }
      let target = directory.join(Path("./.git"))
      return self.show(
        Opening(target, key),
        cmd=request_git_worktree(target, send),
      )
    }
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
  self.show(Submitting, cmd=emit(Submit(Git(path, operation, receive))))
}

///|
fn GitState::refresh(self : GitState, step : GitStep) -> (GitState, Cmd) {
  ({ ..self, step, error: "", revision: self.revision + 1, }, @rabbita.none)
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
