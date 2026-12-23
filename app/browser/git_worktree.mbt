///|
fn git_worktree_can_open(tree : @tuzi.GitWorktree) -> Bool {
  !tree.current && !tree.bare && !tree.prunable
}

///|
fn request_git_worktree(target : Path, send : Emit[GitMsg]) -> Cmd {
  request_api(
    "/api/entry",
    body=ToJson::to_json(@tuzi.DirectoryRequest::{ path: target, }),
    send.map(result => GitWorktreeLoaded(result)),
  )
}
