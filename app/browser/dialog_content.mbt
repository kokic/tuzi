///|
fn dialog_view(model : Val[Model], emit : Emit[Msg]) -> Val[Html] {
  let jobs = model.map(model => model.jobs)
  let busy = jobs.map(jobs => jobs.submitting())
  model
  .map(model => (model.dialog_id, model.dialog))
  .switch_by(
    by=route => if route.1 is Nil { "closed" } else { route.0.to_string() },
    route => {
      let (id, dialog) = route
      let send = emit.map(message => FromDialog(id, message))
      let body = match dialog {
        Nil => return Val::constant(@html.nothing)
        Help => Val::constant(help_dialog(send))
        Filter => filter_dialog(model, send)
        Activity => activity_dialog(jobs, send)
        Bookmarks(side) =>
          bookmarks_dialog(model.map(m => m.bookmarks), side, send)
        Goto(side, path) =>
          goto_dialog(side, path, model.map(m => m.entry_appearance), send)
        Progress(batch) => jobs.view(jobs => progress_dialog(batch, jobs, send))
        TaskDetails(task) =>
          jobs.view(jobs => task_details_dialog(jobs, task, send))
        Info(path, entry) => information_dialog(id, path, entry, jobs, send)
        Markdown(path, pane, fragment) =>
          markdown_dialog(id, path, pane, fragment, send)
        TextPreview(path) => text_preview_dialog(path, send)
        SessionPreview(path) => session_preview_dialog(id, path, send)
        FileForm(form) => file_form_dialog(form, busy, send)
        DeleteConfirm(paths) =>
          busy.view(disabled => {
            destructive_confirm_dialog(
              "Delete \{paths.length()} item(s)?",
              "The selected files and directories will be permanently deleted, including directory contents.",
              paths.map(path => (path.basename(), path.to_string())),
              send,
              send(Submit(Direct(paths.map(path => Delete(target=path)), None))),
              disabled~,
            )
          })
      }
      // Until acceptance, progress covers the live form instead of replacing it.
      let visible = match dialog {
        FileForm(_) | Info(_, _) =>
          body.view2(jobs, (content, jobs) => {
            match jobs.pending {
              EditorProgress(owner, batch) if owner == id =>
                progress_dialog(batch, jobs, send)
              _ => content
            }
          })
        _ => body
      }
      visible.view(content => {
        div(
          style=["display: contents"],
          Map::from_array([(id.to_string(), content)]),
        )
      })
    },
  )
}

///|
fn destructive_confirm_dialog(
  title : String,
  description : String,
  items : Array[(String, String)],
  emit : Emit[Msg],
  submit : Cmd,
  action~ : String = "Delete",
  error~ : String = "",
  back? : Cmd,
  disabled~ : Bool = false,
) -> Html {
  modal(
    title,
    emit,
    description~,
    submit?=if disabled { None } else { Some(submit) },
    back?,
    [
      ..if error.is_empty() {
        []
      } else {
        [
          @rui.alert(variant=Destructive, [
            @rui.alert_title("\{action} failed"),
            @rui.alert_description(task_output_view(error)),
          ]),
        ]
      },
      @rui.scroll_area(
        attrs=@html.Attrs::build().autofocus(true),
        style=["height: auto", "max-height: 60dvh"],
        @rui.item_group(
          Map::from_iter(
            items
            .iter()
            .map(item => {
              let (label, detail) = item
              (
                detail,
                @rui.item(
                  @rui.item_content([
                    @rui.item_title(label),
                    @rui.item_description(detail),
                  ]),
                ),
              )
            }),
          ),
        ),
      ),
      dialog_confirm_footer_view(
        label=action,
        on_confirm=submit,
        variant=Destructive,
        disabled~,
      ),
    ],
  )
}
