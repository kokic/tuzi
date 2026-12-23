///|
fn GitState::open_worktree(
  self : GitState,
  info : @tuzi.GitInfo,
  directory : Path,
  send : Emit[GitMsg],
) -> (GitState, Cmd) {
  guard info.worktrees.any(tree => {
    tree.path == directory && !tree.current && !tree.bare && !tree.prunable
  }) else {
    return (self, @rabbita.none)
  }
  let path = directory.join(Path("./.git"))
  self.show(
    Opening,
    cmd=request_api(
      "/api/entry",
      body=ToJson::to_json(@tuzi.DirectoryRequest::{ path, }),
      result => send(GitWorktreeLoaded(path, result)),
    ),
  )
}
