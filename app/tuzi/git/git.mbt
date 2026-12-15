///|
using @uniform_path {type Path}

///|
pub suberror GitError {
  GitMissing
  OperationBlocked(String)
  BranchChanged
  InvalidGitPath(Path)
  InvalidLocalReference(String)
  InvalidSwitchReference(String)
  WorktreeNotFound(Path)
  WorktreeInUse(Path)
  CommandFailed(code~ : Int32, stdout~ : String, stderr~ : String)
}

///|
pub extend GitError with Show::{to_string, output}

///|
pub impl Show for GitError with fn to_string(self) {
  match self {
    GitMissing => "Install Git to enable this operation"
    OperationBlocked(reason) => reason
    BranchChanged => "The selected branch is no longer current"
    InvalidGitPath(_) => "Expected a .git file or directory"
    InvalidLocalReference(_) => "Expected a local branch reference"
    InvalidSwitchReference(_) => "Expected a local or remote branch reference"
    WorktreeNotFound(path) => "No Git worktree is registered at \{path}"
    WorktreeInUse(path) =>
      "Cannot remove the worktree at \{path}: it is the main worktree, the current worktree, or locked"
    CommandFailed(code~, stdout~, stderr~) => {
      let output = (stdout + stderr).trim().to_owned()
      guard !output.is_empty() else { "Git exited with status \{code}" }
      output
    }
  }
}

///|
async fn git_command(
  arguments : Array[String],
  stdin~ : @process.ProcessInput = Empty,
) -> (Int32, String, String) {
  let output = @process.run(
    "git",
    arguments,
    stdin~,
    stdout=Collect,
    stderr=Collect,
    extra_env={ "GIT_TERMINAL_PROMPT": "0", "GCM_INTERACTIVE": "Never" },
    no_console_window=true,
  ) catch {
    @os_error.OsError(NotFound, ..) => raise GitMissing
    error => raise error
  }
  (output.exit_code, output.stdout_text(), output.stderr_text())
}

///|
async fn checked_git(
  directory : Path,
  arguments : Array[String],
  stdin~ : @process.ProcessInput = Empty,
  allow_missing~ : Bool = false,
) -> (String, String) {
  let (code, stdout, stderr) = git_command(
    ["-C", directory.to_native(), "-c", "color.ui=false", ..arguments],
    stdin~,
  )
  if allow_missing && code == 1 {
    return ("", "")
  }
  guard code == 0 else { raise CommandFailed(code~, stdout~, stderr~) }
  (stdout, stderr)
}

///|
pub async fn read_git_info(path : Path) -> @shared.GitInfo {
  guard path.basename() == ".git" else { raise InvalidGitPath(path) }
  let directory = path.dirname()
  let (output, _) = checked_git(directory, [
    "for-each-ref", "--format=%(refname)%09%(refname:short)%09%(symref)", "refs/heads/",
    "refs/remotes/",
  ]) catch {
    GitMissing =>
      return { available: false, current: "", branches: [], worktrees: [], }
    error => raise error
  }
  let branches : Array[@shared.GitBranch] = []
  for line in output.split("\n") {
    guard line.split("\t").to_array() is [reference, name, symbolic] &&
      symbolic.trim().is_empty() else {
      continue
    }
    branches.push({ reference: reference.to_owned(), name: name.to_owned(), })
  }
  let current = current_branch(directory)
  {
    available: true,
    current: current.unwrap_or(""),
    branches,
    worktrees: read_worktrees(directory),
  }
}

///|
async fn current_branch(directory : Path) -> String? {
  let (head, _) = checked_git(
    directory,
    ["symbolic-ref", "--quiet", "HEAD"],
    allow_missing=true,
  )
  @shared.local_branch_name(head.trim().to_owned())
}

///|
/// Reads the worktrees registered for the repository checked out at `directory`.
async fn read_worktrees(directory : Path) -> Array[@shared.GitWorktree] {
  let (output, _) = checked_git(directory, [
    "worktree", "list", "--porcelain", "-z",
  ])
  parse_worktree_list(output, current_worktree_path(directory))
}

///|
/// Path of the worktree `directory` itself, as Git reports it.
async fn current_worktree_path(directory : Path) -> String {
  let (code, stdout, _) = git_command([
    "-C",
    directory.to_native(),
    "rev-parse",
    "--path-format=absolute",
    "--show-toplevel",
  ]) catch {
    _ => return ""
  }
  guard code == 0 else { return "" }
  stdout.strip_suffix("\n").map_or(stdout, path => path.to_owned())
}

///|
fn parse_worktree_list(
  output : String,
  current : String,
) -> Array[@shared.GitWorktree] {
  let worktrees : Array[@shared.GitWorktree] = []
  for block in output.split("\u0000\u0000") {
    if parse_worktree_block(block.to_owned(), worktrees.length(), current)
      is Some(worktree) {
      worktrees.push(worktree)
    }
  }
  worktrees
}

///|
fn parse_worktree_block(
  block : String,
  index : Int32,
  current : String,
) -> @shared.GitWorktree? {
  let lines = block.split("\u0000").to_array()
  let field = prefix => {
    lines
    .iter()
    .find_first(line => line.has_prefix(prefix))
    .map(line => line[prefix.length():].to_owned())
  }
  guard field("worktree ") is Some(path) else { return None }
  Some({
    path: Path(path),
    head: field("HEAD ").unwrap_or(""),
    branch: field("branch "),
    main: index == 0,
    current: path == current,
    bare: lines.contains("bare"),
    detached: lines.contains("detached"),
    locked: lines.any(line => line == "locked" || line.has_prefix("locked ")),
    prunable: lines.any(line => {
      line == "prunable" || line.has_prefix("prunable ")
    }),
  })
}
