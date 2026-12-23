///|
priv enum TaskMsg {
  TasksSubmitted(
    SubmissionContext,
    Result[@tuzi.TaskSubmission, RequestFailure],
  )
  TaskOpen(Int32)
  TaskSocket(Int32, @websocket.Event)
  TaskSocketFailed(Int32, String)
  TaskReconnect(Int32)
  TaskConnectionCheck(Int32)
}

///|
priv enum SubmissionOutcome {
  Accepted
  Rejected(String)
  Unconfirmed(String)
}

///|
priv enum SubmissionContext {
  Files(SelectionSubmission?, Emit[String]?)
  Git(Emit[SubmissionOutcome])
}

///|
#derive(Eq)
priv enum PendingSubmission {
  Idle
  Files(Int32, ProgressBatch)
  Git
}

///|
#derive(Eq)
priv struct TaskState {
  items : Array[Task]
  session : String
  revision : Int32
  connection : TaskConnection
  pending : PendingSubmission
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
