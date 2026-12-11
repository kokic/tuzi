///|
fn Model::open_worktree_removal(
  model : Model,
  id : Int32,
  path : Path,
) -> Model {
  guard model.dialog is GitInfo(context) &&
    context.entry.id == id &&
    model.git_idle(context) &&
    context.panel.info is Some(info) else {
    return model
  }
  guard removable_worktree(info, path) is Some(worktree) else { return model }
  {
    ..model,
    dialog: RemoveWorktreeConfirm(context~, worktree~),
    dialog_error: "",
  }
}

///|
fn Model::submit_worktree_removal(
  model : Model,
  context : GitContext,
  worktree : @tuzi.GitWorktree,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard model.git_idle(context) &&
    context.panel.info is Some(info) &&
    removable_worktree(info, worktree.path) is Some(_) else {
    return (model, @rabbita.none)
  }
  model.submit_git_dialog_task(
    context,
    RemoveWorktree(worktree.path),
    restore=RemoveWorktreeConfirm(context~, worktree~),
    emit,
  )
}
