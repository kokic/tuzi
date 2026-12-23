///|
// Only a definite rejection permits returning to the editor. A lost HTTP
// response can mean that the server is already executing the operation.
fn submission_rejected(
  result : Result[@tuzi.TaskSubmission, RequestFailure],
) -> Bool {
  match result {
    Ok(submission) => submission.results.all(item => item is Failure(_))
    Err(Rejected(_)) => true
    Err(Unconfirmed(_)) => false
  }
}

///|
fn Model::start_file_operations(
  model : Model,
  operations : Array[FileOperation],
  emit : Emit[Msg],
  selection? : SelectionSubmission,
  rejected? : Emit[String],
) -> (Model, Cmd)? {
  guard !model.jobs.submitting() && !operations.is_empty() else { return None }
  let batch = ProgressBatch::initialize(operations)
  let owner = if rejected is Some(_) {
    model
  } else {
    model.open_dialog(Progress(batch))
  }
  Some(
    owner.submit_tasks(
      operations.map(operation => TaskKind::File(operation)),
      Files(owner.dialog_id, batch),
      Files(selection, rejected),
      emit,
    ),
  )
}

///|
fn Model::submit_dialog_files(
  model : Model,
  operations : Array[FileOperation],
  rejected : Emit[String]?,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard model.start_file_operations(operations, emit, rejected?)
    is Some(started) else {
    return (
      model,
      rejected.map_or(@rabbita.none, report => {
        report("Another submission is in progress")
      }),
    )
  }
  started
}

///|
fn Model::submit_git(
  model : Model,
  path : Path,
  operation : GitOperation,
  receive : Emit[Result[Unit, String]],
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard !model.jobs.submitting() &&
    !model.jobs.items.any(task => {
      task.is_git_for(path) && task.status.is_active()
    }) else {
    return (model, receive(Err("Another operation is in progress")))
  }
  model.submit_tasks([Git({ path, operation, })], Git, Git(receive), emit)
}

///|
fn Model::submit_tasks(
  model : Model,
  kinds : Array[TaskKind],
  pending : PendingSubmission,
  context : SubmissionContext,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let count = kinds.length()
  (
    { ..model, jobs: { ..model.jobs, pending, submit_error: "", }, },
    request_api("/api/tasks", body=Json(kinds), (
      result : Result[@tuzi.TaskSubmission, RequestFailure],
    ) => {
      let result = match result {
        Ok(submission) if submission.results.length() != count =>
          Err(Unconfirmed("Unexpected number of submission results"))
        _ => result
      }
      emit(TaskEvent(TasksSubmitted(context, result)))
    }),
  )
}

///|
fn Model::finish_submission(
  model : Model,
  context : SubmissionContext,
  result : Result[@tuzi.TaskSubmission, RequestFailure],
) -> (Model, Cmd) {
  let submit_error = match result {
    Ok(submission) =>
      submission.results
      .filter_map(item => {
        match item {
          Success(_) => None
          Failure(error) => Some(error.message)
        }
      })
      .join("\n")
    Err(error) => error.submission_message()
  }
  let pending = model.jobs.pending
  let model = { ..model, jobs: { ..model.jobs, pending: Idle, submit_error, }, }
  match context {
    Git(receive) =>
      (
        model,
        receive(
          if submission_rejected(result) {
            Err(submit_error)
          } else {
            Ok(())
          },
        ),
      )
    Files(selection, rejected) => {
      let model = selection.map_or(model, selection => {
        model.clear_accepted_selection(selection, result)
      })
      guard pending is Files(owner, batch) &&
        model.dialog != Nil &&
        model.dialog_id == owner else {
        return (model, @rabbita.none)
      }
      if rejected is Some(report) && submission_rejected(result) {
        return (model, report(submit_error))
      }
      (
        model.open_dialog(Progress(batch.submitted(result))).refresh_progress(),
        @rabbita.none,
      )
    }
  }
}
