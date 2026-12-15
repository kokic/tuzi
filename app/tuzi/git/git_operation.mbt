///|
pub suberror GitBusy {
  GitBusy
}

///|
let git_locks : Map[String, @async.Mutex] = Map([])

///|
priv enum GitPlan {
  Command(Array[String])
  OnBranch(String?, Array[Array[String]])
  Squash(String)
  Remove(Path, force~ : Bool)
}

///|
pub fn prepare_git(
  request : @shared.GitRequest,
) -> (async () -> String) raise GitError {
  let plan : GitPlan = match request.operation {
    Pull => OnBranch(None, [["pull", "--ff-only"]])
    Push => OnBranch(None, [["push"]])
    Rebase(branch) =>
      OnBranch(Some(branch), [["fetch", "origin"], ["rebase", "origin/main"]])
    ForcePush(branch) => {
      let reference = "refs/heads/" + branch
      OnBranch(Some(branch), [
        [
          "push",
          "--force-with-lease",
          "--no-follow-tags",
          "origin",
          "\{reference}:\{reference}",
        ],
      ])
    }
    Squash(branch) => Squash(branch)
    Prune => Command(["remote", "prune", "origin"])
    PruneWorktrees => Command(["worktree", "prune"])
    RemoveWorktree(target) => Remove(target, force=false)
    ForceRemoveWorktree(target) => Remove(target, force=true)
    DeleteBranch(target) =>
      Command(["branch", "-d", "--", local_branch(target)])
    ForceDeleteBranch(target) =>
      Command(["branch", "-D", "--", local_branch(target)])
    RenameBranch(target, new_name) =>
      Command(["branch", "-m", "--", local_branch(target), new_name])
    Switch(target) =>
      match () {
        _ if target.has_prefix("refs/remotes/") =>
          Command(["switch", "--track", "--", target])
        _ if @shared.local_branch_name(target) is Some(name) =>
          Command(["switch", "--no-guess", "--", name])
        _ => raise InvalidSwitchReference(target)
      }
  }
  () => run_git(request.path.dirname(), plan)
}

///|
fn local_branch(reference : String) -> String raise GitError {
  guard @shared.local_branch_name(reference) is Some(name) else {
    raise InvalidLocalReference(reference)
  }
  name
}

///|
async fn run_git(directory : Path, plan : GitPlan) -> String {
  let (common, _) = checked_git(directory, [
    "rev-parse", "--path-format=absolute", "--git-common-dir",
  ])
  let key = @fsops.filesystem_path_key(
    @fsops.path_from_native(@async_fs.realpath(common.trim().to_owned())),
  )
  let lock = git_locks.get_or_init(key, () => @async.Mutex())
  guard lock.try_acquire() else { raise GitBusy }
  defer {
    lock.release()
    git_locks.remove(key)
  }
  match plan {
    Command(args) => run_command(directory, args)
    Remove(target, force~) => {
      validate_worktree_removal(directory, target)
      let flags = if force { ["--force"] } else { [] }
      run_command(
        directory,
        ["worktree", "remove", ..flags, "--", target.to_native()],
      )
    }
    OnBranch(expected, commands) => {
      let output = []
      for args in commands {
        guard current_branch(directory) is Some(current) else {
          raise OperationBlocked(
            "This operation requires a checked-out branch (HEAD is detached)",
          )
        }
        if expected is Some(branch) && current != branch {
          raise BranchChanged
        }
        let (stdout, stderr) = checked_git(directory, args)
        for stream in [stdout, stderr] {
          let text = stream.trim()
          if !text.is_empty() {
            output.push(text.to_owned())
          }
        }
      }
      output.join("\n")
    }
    Squash(branch) => squash_branch(directory, branch)
  }
}

///|
async fn run_command(directory : Path, arguments : Array[String]) -> String {
  let (stdout, stderr) = checked_git(directory, arguments)
  stdout + stderr
}

///|
/// Checks the removal target against the worktrees Git reports, so a
/// client-supplied path can never remove anything else.
async fn validate_worktree_removal(directory : Path, target : Path) -> Unit {
  let worktrees = read_worktrees(directory)
  guard worktrees.iter().find_first(worktree => worktree.path == target)
    is Some(worktree) else {
    raise WorktreeNotFound(target)
  }
  guard worktree.can_remove() else { raise WorktreeInUse(target) }
}

///|
async fn squash_parent(
  directory : Path,
  branch : String,
  tip : String,
) -> String {
  let origin = "refs/remotes/origin/"
  let (remote, _) = checked_git(
    directory,
    ["symbolic-ref", "--quiet", origin + "HEAD"],
    allow_missing=true,
  )
  let names = match remote.trim().to_owned().strip_prefix(origin) {
    Some(name) => [name.to_owned()]
    None => ["main", "master"]
  }
  let refs = []
  for name in names {
    refs.push("refs/heads/" + name)
    refs.push(origin + name)
  }
  let (output, _) = checked_git(
    directory,
    ["for-each-ref", "--format=%(refname)", ..refs],
  )
  // for-each-ref also returns descendants of each requested ref.
  let found = output
    .split("\n")
    .map(line => line.to_owned())
    .filter(reference => refs.contains(reference))
    .to_array()
  guard names.filter(name => {
      found.contains("refs/heads/" + name) || found.contains(origin + name)
    })
    is [default_branch] else {
    raise OperationBlocked("Cannot identify the default branch")
  }
  guard branch != default_branch else {
    raise OperationBlocked("Cannot squash the default branch")
  }
  let (base, _) = checked_git(
    directory,
    ["merge-base", "--all", tip, ..found],
    allow_missing=true,
  )
  let parent = base.trim().to_owned()
  guard !parent.is_empty() && !parent.contains("\n") else {
    raise OperationBlocked(
      "Squash requires a unique merge base with the default branch",
    )
  }
  parent
}

///|
async fn squash_branch(directory : Path, branch : String) -> String {
  guard current_branch(directory) == Some(branch) else { raise BranchChanged }
  let head = "refs/heads/" + branch
  let (revision, _) = checked_git(directory, ["rev-parse", "--verify", head])
  let tip = revision.trim().to_owned()
  let parent = squash_parent(directory, branch, tip)
  let (log, _) = checked_git(directory, [
    "log",
    "--reverse",
    "--topo-order",
    "--no-show-signature",
    "--no-notes",
    "--encoding=UTF-8",
    "-z",
    "--format=format:%B",
    "\{parent}..\{tip}",
    "--",
  ])
  let messages = log.split("\u0000").to_array()
  guard messages.length() >= 2 else {
    return "The current branch has fewer than two commits of its own."
  }
  let (git_dir, _) = checked_git(directory, ["rev-parse", "--absolute-git-dir"])
  let state = @async_fs.readdir(git_dir.trim())
  let markers = [
    "MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "rebase-apply", "rebase-merge",
    "sequencer", "BISECT_START",
  ]
  guard !markers.any(marker => state.contains(marker)) else {
    raise OperationBlocked(
      "Finish the in-progress Git operation before squashing",
    )
  }
  let (status, _) = checked_git(directory, [
    "status", "--porcelain", "--untracked-files=normal", "--ignore-submodules=none",
  ])
  guard status.is_empty() else {
    raise OperationBlocked("Squash requires a clean working tree")
  }
  let mut id = ""
  @async.with_task_group() <| group => {
    let (reader, writer) = @process.write_to_process()
    defer reader.close()
    group.spawn_bg() <| () => {
      defer writer.close()
      writer.text.write(messages.join("\n"))
    }
    let (commit, _) = checked_git(
      directory,
      [
        "-c",
        "i18n.commitEncoding=UTF-8",
        "commit-tree",
        "\{tip}^{tree}",
        "-p",
        parent,
        "-F",
        "-",
      ],
      stdin=Shared(reader),
    )
    id = commit.trim().to_owned()
  }
  guard id.length() >= 7 else { raise OperationBlocked("Missing commit ID") }
  // An external checkout can change HEAD without moving the original branch tip.
  guard current_branch(directory) == Some(branch) else { raise BranchChanged }
  ignore(
    checked_git(directory, [
      "update-ref", "--no-deref", "--create-reflog", "-m", "squash: combine branch-only commits",
      head, id, tip,
    ]),
  )
  "Squashed \{messages.length()} commits on \{branch} into \{id[:7]}. Previous HEAD: \{tip}"
}
