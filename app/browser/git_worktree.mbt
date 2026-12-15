///|
fn Model::open_git_worktree(
  model : Model,
  id : Int32,
  directory : Path,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard model.dialog is GitInfo(context) &&
    context.entry.id == id &&
    model.git_idle(context) &&
    context.panel.info is Some(info) &&
    info.worktrees.any(tree => {
      tree.path == directory && !tree.current && !tree.bare && !tree.prunable
    }) else {
    return (model, @rabbita.none)
  }
  let path = directory.join(Path("./.git"))
  let request_id = context.panel.request_id + 1
  let panel = { ..context.panel, loading: true, request_id, error: "", }
  (
    { ..model, dialog: GitInfo({ ..context, panel, }), },
    request_api(
      "/api/entry",
      body=ToJson::to_json(@tuzi.DirectoryRequest::{ path, }),
      result => emit(GitEvent(GitWorktreeLoaded(id, request_id, path, result))),
    ),
  )
}
