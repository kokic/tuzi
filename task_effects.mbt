///|
pub fn TaskKind::affected_directories(self : TaskKind) -> Array[Path] {
  match self {
    File(Delete(target~)) => [target.dirname()]
    File(Rename(source~, ..)) => [source.dirname()]
    File(CreateFile(parent~, ..)) | File(Mkdir(parent~, ..)) => [parent]
    File(Zip(directory~, ..)) => [directory]
    File(Unzip(destination~, ..)) => [destination.dirname(), destination]
    File(Copy(destination~, ..)) | File(CreateLink(destination~, ..)) =>
      [destination.dirname()]
    File(Move(source~, destination~)) =>
      [source.dirname(), destination.dirname()]
    File(EditLink(source~, destination~, ..)) =>
      [source.dirname(), destination.dirname(), source, destination]
    Git(request) => {
      let extra = match request.operation {
        RemoveWorktree(target) | ForceRemoveWorktree(target) =>
          [target.dirname()]
        _ => []
      }
      [request.path.dirname(), ..extra]
    }
  }
}

///|
pub fn TaskKind::affects_listing(kind : TaskKind, directory : Path) -> Bool {
  if kind
    .affected_directories()
    .any(changed => directory == changed || directory == changed.dirname()) {
    return true
  }
  match kind {
    File(Delete(target~)) => directory_contains(target, directory)
    File(Rename(source~, new_name~)) =>
      directory_contains(source, directory) ||
      directory_contains(
        source.dirname().join(Path("./\{new_name}")),
        directory,
      )
    File(Copy(destination~, ..)) | File(CreateLink(destination~, ..)) =>
      directory_contains(destination, directory)
    File(Unzip(destination~, ..)) => directory_contains(destination, directory)
    File(Move(source~, destination~))
    | File(EditLink(source~, destination~, ..)) =>
      directory_contains(source, directory) ||
      directory_contains(destination, directory)
    File(Mkdir(parent~, name~)) => directory == parent.join(Path("./\{name}"))
    File(CreateFile(..)) | File(Zip(..)) => false
    Git(request) => {
      let subtree = match request.operation {
        Pull | Switch(_) | Rebase(_) => request.path.dirname()
        RemoveWorktree(target) | ForceRemoveWorktree(target) => target.dirname()
        Push
        | ForcePush(_)
        | Squash(_)
        | DeleteBranch(_)
        | ForceDeleteBranch(_)
        | RenameBranch(_, _)
        | Prune
        | PruneWorktrees => request.path
      }
      directory_contains(subtree, directory)
    }
  }
}

///|
pub fn directory_contains(directory : Path, path : Path) -> Bool {
  for current = path {
    if current == directory {
      break true
    }
    let parent = current.dirname()
    guard parent != current else { break false }
    continue parent
  }
}
