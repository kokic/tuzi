///|
priv enum GitMsg {
  GitRefresh
  GitLoaded(String, Result[@tuzi.GitInfo, RequestFailure])
  GitRun(GitOperation)
  GitRenameOpen(String)
  GitWorktreeOpen(Path)
  GitWorktreeLoaded(Result[Entry, RequestFailure])
  GitInput(String)
  GitBack
  GitSubmit
  GitSubmitted(GitStep, SubmissionOutcome)
}

///|
#derive(Eq)
priv enum GitStep {
  Panel
  Opening(Path)
  Submitting
  Rename(String, String)
  Confirm(GitConfirmation)
}

///|
#derive(Eq)
priv struct GitConfirmation {
  operation : GitOperation
  action : String
  target : String
  description : String
}

///|
#derive(Eq)
priv struct GitActivity {
  key : String
  task : Task?
  busy : Bool
}

///|
#derive(Eq)
priv struct GitState {
  step : GitStep
  error : String
  revision : Int32
  snapshot : (String, @tuzi.GitInfo)?
  load_error : String?
}

///|
#derive(Eq)
priv struct GitPanel {
  info : @tuzi.GitInfo?
  error : String
  loading : Bool
  disabled : Bool
  task : Task?
}

///|
fn GitState::activity(
  self : GitState,
  path : Path,
  jobs : TaskState,
) -> GitActivity {
  // Branches and worktree registrations are shared, but the output history
  // shown when idle belongs to the worktree the user opened.
  fn related(task : Task) -> Bool {
    guard task.kind is Git(request) else { return false }
    if request.path == path {
      return true
    }
    guard self.snapshot is Some((_, info)) else { return false }
    let directory = request.path.dirname()
    info.worktrees.any(tree => tree.path == directory)
  }
  let completed = jobs.items
    .iter()
    .find_first(task => !task.status.is_active() && related(task))
  let active = jobs.items
    .iter()
    .find_first(task => task.status.is_active() && related(task))
  let id = completed.map_or(-1, task => task.id)
  let task = if active is Some(_) {
    active
  } else {
    latest_git_task(jobs.items, path)
  }
  {
    key: "\{jobs.session}:\{id}:\{self.revision}",
    task,
    busy: jobs.submitting() || active is Some(_),
  }
}

///|
fn GitState::show(
  self : GitState,
  step : GitStep,
  error~ : String = "",
  cmd~ : Cmd = @rabbita.none,
) -> (GitState, Cmd) {
  ({ ..self, step, error, }, cmd)
}

///|
fn GitStep::valid(self : GitStep, info : @tuzi.GitInfo) -> Bool {
  guard info.available else { return false }
  match self {
    Rename(reference, _) => git_rename_target(info, reference) is Some(_)
    Confirm(confirm) =>
      git_confirmation(info, confirm.operation) == Some(confirm)
    Panel => true
    Opening(_) | Submitting => false
  }
}
