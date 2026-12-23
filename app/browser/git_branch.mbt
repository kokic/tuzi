///|
fn git_branch_is_current(
  branch : @tuzi.GitBranch,
  info : @tuzi.GitInfo,
) -> Bool {
  branch.reference == "refs/heads/" + info.current
}

///|
fn git_branch_can_switch(
  branch : @tuzi.GitBranch,
  info : @tuzi.GitInfo,
) -> Bool {
  !git_branch_is_current(branch, info) &&
  info.worktree_for_branch(branch.reference) is None
}

///|
fn git_branch_can_delete(
  branch : @tuzi.GitBranch,
  info : @tuzi.GitInfo,
) -> Bool {
  branch.local_name() is Some(_) && git_branch_can_switch(branch, info)
}

///|
fn git_rename_target(
  info : @tuzi.GitInfo,
  reference : String,
) -> @tuzi.GitBranch? {
  info.branches
  .iter()
  .find_first(branch => {
    branch.reference == reference && branch.local_name() is Some(_)
  })
}

///|
fn git_branch_title(
  action : String,
  branch : @tuzi.GitBranch,
  info : @tuzi.GitInfo,
) -> String {
  guard info.worktree_for_branch(branch.reference) is Some(worktree) else {
    return action
  }
  action + " · checked out in worktree " + worktree.path.to_string()
}
