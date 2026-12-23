///|
fn Model::update_tasks(
  model : Model,
  msg : TaskMsg,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  match msg {
    TasksSubmitted(owner, source, result) =>
      model.finish_submission(owner, source, result)
    TaskOpen(reference) => {
      guard model.jobs.contains(reference) else {
        return (model, @rabbita.none)
      }
      (model.open_dialog(TaskDetails(reference)), @rabbita.none)
    }
    TaskSocket(generation, event) =>
      model.handle_task_socket(generation, event, emit)
    TaskSocketFailed(generation, error) =>
      model.retry_task_socket(generation, error, emit)
    TaskReconnect(generation) => model.reconnect_tasks(generation, emit)
    TaskConnectionCheck(generation) =>
      model.check_task_connection(generation, emit)
  }
}

///|
fn TaskState::contains(self : TaskState, reference : TaskRef) -> Bool {
  self.session == reference.session &&
  self.items.any(task => task.id == reference.id)
}

///|
fn TaskState::receive(
  self : TaskState,
  snapshot : @tuzi.TaskSnapshot,
) -> (TaskState, Array[Task]) {
  guard self.session != snapshot.session || snapshot.revision > self.revision else {
    return ({ ..self, sync_error: "", }, [])
  }
  let previous_statuses = if self.session == snapshot.session {
    Map::from_iter(self.items.iter().map(task => (task.id, task.status)))
  } else {
    {}
  }
  let changed = snapshot.tasks.filter(task => {
    !task.status.is_active() &&
    previous_statuses.get(task.id) != Some(task.status)
  })
  let awaiting_git = self.awaiting_git.filter(pair => {
    let reference = pair.1
    if reference.session == snapshot.session {
      !snapshot.tasks.any(task => task.id == reference.id)
    } else {
      self.session == snapshot.session
    }
  })
  (
    {
      ..self,
      awaiting_git,
      items: snapshot.tasks,
      session: snapshot.session,
      revision: snapshot.revision,
      sync_error: "",
    },
    changed,
  )
}

///|
fn Task::affects_listing(task : Task, directory : Path) -> Bool {
  if task.kind.affects_listing(directory) {
    return true
  }
  guard task.status is Failed({ code: NotFound, .. }) else { return false }
  match task.kind {
    File(Copy(source~, ..) | Unzip(source~, ..)) =>
      directory == source.dirname() ||
      directory == source.dirname().dirname() ||
      directory_contains(source, directory)
    _ => false
  }
}

///|
fn Model::receive_tasks(model : Model, snapshot : @tuzi.TaskSnapshot) -> Model {
  let (jobs, changed) = model.jobs.receive(snapshot)
  let restarted = !model.jobs.session.is_empty() &&
    model.jobs.session != jobs.session
  let model = match model.dialog {
    TaskDetails(_) if restarted => model.close_dialog()
    Progress(batch) if restarted && batch.session == model.jobs.session =>
      model.close_dialog()
    _ => model
  }
  let affected = path => {
    restarted || changed.any(task => task.affects_listing(path))
  }
  let updated = {
    ..model,
    jobs,
    panes: (
      model.panes.0.invalidate(affected),
      model.panes.1.invalidate(affected),
    ),
  }
  updated.refresh_progress()
}
