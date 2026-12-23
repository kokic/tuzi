///|
priv enum TaskMsg {
  TasksSubmitted(
    SubmissionOrigin,
    Submission,
    Result[@tuzi.TaskSubmission, RequestFailure],
  )
  TaskOpen(TaskRef)
  TaskSocket(Int32, @websocket.Event)
  TaskSocketFailed(Int32, String)
  TaskReconnect(Int32)
  TaskConnectionCheck(Int32)
}

///|
#derive(Eq)
priv struct TaskRef {
  session : String
  id : Int32
}

///|
priv struct SubmissionOrigin {
  dialog_id : Int32
  session : String
}

///|
priv enum SubmissionOutcome {
  Accepted(TaskRef)
  Rejected(String)
  Unconfirmed(String)
}

///|
priv enum Submission {
  Direct(Array[FileOperation], SelectionSubmission?)
  Editor(FileOperation, Emit[String])
  Git(Path, GitOperation, Emit[SubmissionOutcome])
}

///|
#derive(Eq)
priv enum PendingSubmission {
  Idle
  EditorProgress(Int32, ProgressBatch)
  Sending
}

///|
#derive(Eq)
priv struct TaskState {
  items : Array[Task]
  session : String
  revision : Int32
  connection : TaskConnection
  pending : PendingSubmission
  awaiting_git : Array[(Path, TaskRef)]
  sync_error : String
  submit_error : String
}

///|
fn TaskState::initialize() -> TaskState {
  {
    items: [],
    session: "",
    revision: -1,
    connection: {
      generation: 0,
      phase: Connecting,
      retry_delay: 1_000,
      received: false,
    },
    pending: Idle,
    awaiting_git: [],
    sync_error: "",
    submit_error: "",
  }
}

///|
fn TaskState::submitting(self : TaskState) -> Bool {
  self.pending != Idle
}

///|
fn TaskState::error(self : TaskState) -> String {
  if self.sync_error.is_empty() {
    self.submit_error
  } else {
    self.sync_error
  }
}

///|
fn Task::summary(task : Task) -> String {
  match task.status {
    Queued => "Queued: \{task.description}"
    Running => "Running: \{task.description}"
    Completed(_) => "Completed: \{task.description}"
    Failed(_) => "Failed: \{task.description}"
  }
}

///|
fn Task::is_git_for(self : Task, path : Path) -> Bool {
  self.kind is Git(request) && request.path == path
}

///|
fn latest_git_task(tasks : Array[Task], path : Path) -> Task? {
  if tasks
    .iter()
    .find_first(task => task.is_git_for(path) && task.status.is_active())
    is Some(task) {
    return Some(task)
  }
  tasks.iter().find_first(task => task.is_git_for(path))
}

///|
fn Task::history_output(task : Task) -> (String, String)? {
  let (label, message) = match task.status {
    Completed(output) => ("Output", output)
    Failed(error) => ("Error details", error.message)
    Queued | Running => return None
  }
  guard !message.is_empty() else { return None }
  Some((label, message))
}
