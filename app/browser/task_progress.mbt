///|
#derive(Eq)
priv enum ProgressState {
  Submitting
  Rejected(@tuzi.ApiFailure)
  Tracking(Int32)
}

///|
#derive(Eq)
priv struct ProgressItem {
  operation : FileOperation
  state : ProgressState
}

///|
// The batch records the HTTP receipt. Only the task stream owns execution state.
#derive(Eq)
priv struct ProgressBatch {
  items : Array[ProgressItem]
  session : String
  error : RequestFailure?
}

///|
fn ProgressBatch::initialize(
  operations : Array[FileOperation],
) -> ProgressBatch {
  {
    items: operations.map(operation => { operation, state: Submitting, }),
    session: "",
    error: None,
  }
}

///|
fn ProgressBatch::submitted(
  self : ProgressBatch,
  result : Result[@tuzi.TaskSubmission, RequestFailure],
) -> ProgressBatch {
  match result {
    Err(error) => { ..self, error: Some(error), }
    Ok(submission) =>
      {
        ..self,
        session: submission.session,
        items: self.items.mapi((index, item) => {
          ..item,
          state: match submission.results[index] {
            Success(id) => Tracking(id)
            Failure(error) => Rejected(error)
          },
        }),
      }
  }
}

///|
fn Model::refresh_progress(model : Model) -> Model {
  guard model.dialog is Progress(batch) &&
    !batch.session.is_empty() &&
    !model.jobs.session.is_empty() else {
    return model
  }
  guard model.jobs.session == batch.session else { return model.close_dialog() }
  let completed = Set::from_iter(
    model.jobs.items
    .iter()
    .filter_map(task => {
      if task.status is Completed(_) {
        Some(task.id)
      } else {
        None
      }
    }),
  )
  if batch.items.all(item => {
      item.state is Tracking(id) && completed.contains(id)
    }) {
    model.close_dialog()
  } else {
    model
  }
}
