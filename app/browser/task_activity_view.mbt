///|
fn activity_dialog(jobs : Val[TaskState], emit : Emit[Msg]) -> Val[Html] {
  let rows = jobs
    .map(jobs => {
      @vector.Vector::from_array(
        jobs.items.map(task => {
          let reference : TaskRef = { session: jobs.session, id: task.id, }
          ("\{reference.session}-\{reference.id}", (reference, task))
        }),
      )
    })
    .assoc((key, row) => {
      row.map(row => {
        let (reference, task) = row
        (key, activity_item_view(task, reference, emit))
      })
    })
  rows.view(rows => {
    modal("Activity", emit, size=WideScroll(tall=true), [
      dialog_body([
        if rows.is_empty() {
          @rui.empty(@rui.empty_header(@rui.empty_title("No tasks yet.")))
        } else {
          let children : Map[String, Html] = Map::from_iter(rows.iter())
          @rui.item_group(children)
        },
      ]),
      dialog_close_footer_view(),
    ])
  })
}

///|
fn activity_item_view(
  task : Task,
  reference : TaskRef,
  emit : Emit[Msg],
) -> Html {
  @rui.item(
    variant=ItemDefault,
    attrs=@html.Attrs::build().role("listitem"),
    style=["flex-wrap: nowrap", "align-items: flex-start"],
    [
      task_summary_view(task),
      @rui.item_actions(
        style=["flex-shrink: 0"],
        @rui.button(
          variant=Outline,
          size=Sm,
          attrs=@html.Attrs::build().aria_label(
            "View details for task #\{task.id}",
          ),
          on_click=emit(TaskEvent(TaskOpen(reference))),
          "View details",
        ),
      ),
    ],
  )
}
