///|
priv enum GitMsg {
  GitRefresh(Int32)
  GitLoaded(Int32, Int32, Result[@tuzi.GitInfo, RequestFailure])
  GitRun(Int32, GitOperation)
  GitRenameOpen(Int32, String)
  GitWorktreeOpen(Int32, Path)
  GitWorktreeLoaded(Int32, Int32, Path, Result[Entry, RequestFailure])
}

///|
#derive(Eq)
priv struct GitContext {
  entry : InfoContext
  panel : GitPanel
}

///|
#derive(Eq)
priv struct GitPanel {
  info : @tuzi.GitInfo?
  loading : Bool
  request_id : Int32
  error : String
}

///|
fn GitPanel::initialize() -> GitPanel {
  { info: None, loading: true, request_id: 0, error: "", }
}

///|
fn GitPanel::receive(
  self : GitPanel,
  result : Result[@tuzi.GitInfo, RequestFailure],
) -> GitPanel {
  match result {
    Ok(info) => { ..self, info: Some(info), loading: false, error: "", }
    Err(error) => { ..self, loading: false, error: error.message(), }
  }
}
