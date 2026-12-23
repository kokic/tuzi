///|
priv enum GitMsg {
  GitRefresh
  GitLoaded(String, Result[@tuzi.GitInfo, RequestFailure])
  GitRun(GitOperation)
  GitRenameOpen(String)
  GitWorktreeOpen(Path)
  GitWorktreeLoaded(Path, Result[Entry, RequestFailure])
  GitInput(String)
  GitBack
  GitSubmit
  GitSubmitted(GitStep, Result[Unit, String])
}

///|
#derive(Eq)
priv enum GitStep {
  Panel
  Opening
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
  snapshot : (String, Result[@tuzi.GitInfo, RequestFailure])?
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
    Opening | Submitting => false
  }
}
