///|
fn Submission::busy(self : Submission, emit : Emit[Msg]) -> Cmd {
  let message = "Another operation is in progress"
  match self {
    Editor(_, reject) => reject(message)
    Git(_, _, receive) => receive(Rejected(message))
    Direct(_, _) => emit(Toast(message, None, @rui.ToastDefault))
  }
}

///|
fn Model::submit_tasks(
  model : Model,
  source : Submission,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard !model.jobs.submitting() else { return (model, source.busy(emit)) }
  let (owner, pending, kinds) : (Model, PendingSubmission, Array[TaskKind]) = match
    source {
    Direct(operations, _) => {
      guard !operations.is_empty() else { return (model, @rabbita.none) }
      let batch = ProgressBatch::initialize(operations)
      (
        model.open_dialog(Progress(batch)),
        Sending,
        operations.map(operation => File(operation)),
      )
    }
    Editor(operation, _) => {
      let batch = ProgressBatch::initialize([operation])
      (model, EditorProgress(model.dialog_id, batch), [File(operation)])
    }
    Git(path, operation, _) => {
      guard !model.jobs.awaiting_git.any(pair => pair.0 == path) &&
        !model.jobs.items.any(task => {
          task.is_git_for(path) && task.status.is_active()
        }) else {
        return (model, source.busy(emit))
      }
      (model, Sending, [Git({ path, operation, })])
    }
  }
  let count = kinds.length()
  let origin : SubmissionOrigin = {
    dialog_id: owner.dialog_id,
    session: owner.jobs.session,
  }
  (
    { ..owner, jobs: { ..owner.jobs, pending, submit_error: "", }, },
    request_api("/api/tasks", body=Json(kinds), (
      result : Result[@tuzi.TaskSubmission, RequestFailure],
    ) => {
      let result = match result {
        Ok(submission) if submission.results.length() != count ||
          submission.session.is_empty() =>
          Err(RequestFailure::Unconfirmed("Invalid task receipt"))
        _ => result
      }
      emit(TaskEvent(TasksSubmitted(origin, source, result)))
    }),
  )
}

///|
// Only a definite rejection permits returning to the editor. A lost response
// can mean that the server is already executing the operation.
fn single_submission_outcome(
  result : Result[@tuzi.TaskSubmission, RequestFailure],
) -> SubmissionOutcome {
  match result {
    Err(Unconfirmed(_) as failure) => Unconfirmed(failure.submission_message())
    Err(Rejected(error)) => Rejected(error.message)
    Ok(receipt) =>
      match receipt.results[0] {
        Success(id) => Accepted({ session: receipt.session, id, })
        Failure(error) => Rejected(error.message)
      }
  }
}

///|
fn Model::finish_submission(
  model : Model,
  origin : SubmissionOrigin,
  source : Submission,
  result : Result[@tuzi.TaskSubmission, RequestFailure],
) -> (Model, Cmd) {
  let submit_error = match result {
    Err(error) => error.submission_message()
    Ok(receipt) =>
      receipt.results
      .filter_map(item => {
        match item {
          Success(_) => None
          Failure(error) => Some(error.message)
        }
      })
      .join("\n")
  }
  let model = { ..model, jobs: { ..model.jobs, pending: Idle, submit_error, }, }
  let current = model.dialog != Nil && model.dialog_id == origin.dialog_id
  match source {
    Git(path, _, receive) => {
      let jobs = model.jobs
      let outcome = match single_submission_outcome(result) {
        Accepted(reference) if jobs.session != origin.session &&
          reference.session != jobs.session =>
          SubmissionOutcome::Unconfirmed(
            "The task was accepted in a different server session. Verify the repository before trying again.",
          )
        outcome => outcome
      }
      // HTTP and the task stream can arrive in either order. Keep the lock
      // across dialog changes until the stream has taken over this exact task.
      let model = if outcome is Accepted(reference) && !jobs.contains(reference) {
        let awaiting_git = [..jobs.awaiting_git, (path, reference)]
        { ..model, jobs: { ..jobs, awaiting_git, }, }
      } else {
        model
      }
      (model, if current { receive(outcome) } else { @rabbita.none })
    }
    Direct(operations, selection) => {
      let model = selection.map_or(model, selection => {
        model.clear_accepted_selection(selection, result)
      })
      guard current else { return (model, @rabbita.none) }
      model.show_receipt(operations, result)
    }
    Editor(operation, reject) => {
      guard current else { return (model, @rabbita.none) }
      match single_submission_outcome(result) {
        Rejected(message) => (model, reject(message))
        Accepted(_) | Unconfirmed(_) => model.show_receipt([operation], result)
      }
    }
  }
}

///|
fn Model::show_receipt(
  model : Model,
  operations : Array[FileOperation],
  result : Result[@tuzi.TaskSubmission, RequestFailure],
) -> (Model, Cmd) {
  let batch = ProgressBatch::initialize(operations).submitted(result)
  (model.open_dialog(Progress(batch)).refresh_progress(), @rabbita.none)
}
