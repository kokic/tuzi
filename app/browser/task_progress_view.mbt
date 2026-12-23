///|
fn progress_dialog(
  batch : ProgressBatch,
  jobs : TaskState,
  emit : Emit[Msg],
) -> Html {
  let statuses = if jobs.session == batch.session {
    Map::from_iter(jobs.items.iter().map(task => (task.id, task.status)))
  } else {
    {}
  }
  let needs_attention = batch.error is Some(_) ||
    batch.items.any(item => {
      match item.state {
        Rejected(_) => true
        Tracking(id) => statuses.get(id) is Some(Failed(_))
        Submitting => false
      }
    })
  let active = batch.error is None &&
    batch.items.any(item => {
      match item.state {
        Submitting => true
        Rejected(_) => false
        Tracking(id) =>
          statuses.get(id).map_or(true, status => status.is_active())
      }
    })
  let mismatch = active &&
    !batch.session.is_empty() &&
    !jobs.session.is_empty() &&
    batch.session != jobs.session
  let interrupted = active &&
    !batch.session.is_empty() &&
    !jobs.sync_error.is_empty()
  let title = match batch.error {
    Some(Rejected(_)) => "Submission rejected"
    Some(Unconfirmed(_)) => "Submission not confirmed"
    None if !active => "Finished"
    None if interrupted => "Reconnecting…"
    None if mismatch => "Task status unavailable"
    None => "In progress"
  }
  let rows = batch.items.map(item => {
    let description = item.operation.description()
    @rui.item(
      variant=ItemDefault,
      attrs=@html.Attrs::build().role("listitem"),
      [
        @rui.item_content(@rui.item_title(description)),
        ..if batch.error is None {
          [
            @rui.item_footer(
              progress_state_view(
                item.state,
                statuses,
                description,
                interrupted~,
                mismatch~,
              ),
            ),
          ]
        },
      ],
    )
  })
  modal(
    title,
    emit,
    size=Wide,
    [
      ..if interrupted {
        [task_error_view(title, jobs.sync_error)]
      } else if mismatch {
        [
          task_error_view(
            title, "The task belongs to a different server session. Check Activity before trying again.",
          ),
        ]
      } else {
        []
      },
      ..batch.error.map_or([], error => {
        [task_error_view(title, error.submission_message())]
      }),
      @rui.scroll_area(@rui.item_group(rows)),
      dialog_close_footer_view(
        label=if needs_attention || mismatch { "Close" } else { "Hide" },
      ),
    ],
  )
}

///|
fn progress_state_view(
  state : ProgressState,
  statuses : Map[Int32, TaskStatus],
  description : String,
  interrupted~ : Bool,
  mismatch~ : Bool,
) -> Html {
  match state {
    Rejected(error) => task_error_view("Submission rejected", error.message)
    Submitting => @rui.spinner(label="Submitting…")
    Tracking(_) if mismatch && !interrupted =>
      badge(variant=Secondary, "Unavailable")
    Tracking(id) =>
      match statuses.get(id) {
        status if interrupted &&
          status.map_or(true, status => status.is_active()) =>
          badge(
            variant=Secondary,
            attrs=@html.Attrs::build().role("status"),
            "Reconnecting…",
          )
        Some(status) => task_status_view(status, description)
        None => @rui.spinner(label="Waiting for task status…")
      }
  }
}
