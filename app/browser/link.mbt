///|
fn Model::create_links_in_other_pane(
  model : Model,
  context : FileActionContext,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let destination = model.pane_at(model.active.other()).path
  guard !context.items.is_empty() &&
    context.items.all(item => item.path.dirname() != destination) else {
    return (model, @rabbita.none)
  }
  let operations = context.items.map(item => {
    FileOperation::CreateLink(
      target=item.path,
      destination=destination.join(Path("./\{item.entry.name}")),
    )
  })
  model
  .start_file_operations(operations, emit, selection?=context.selection)
  .unwrap_or((model, @rabbita.none))
}

///|
#derive(Eq)
priv enum LinkTarget {
  Loading
  Failed(String)
  Ready(String)
}

///|
#derive(Eq)
priv struct LinkEditor {
  path : String
  target : LinkTarget
  status : FileFormStatus
}

///|
priv enum LinkMsg {
  Loaded(Result[Path, RequestFailure])
  PathChanged(String)
  TargetChanged(String)
  Save
  Rejected(String)
}

///|
fn InfoContext::link_dialog(
  context : InfoContext,
  preview : Val[Html],
  panel : Val[Array[Html]],
  busy : Val[Bool],
  emit : Emit[Msg],
  tall~ : Bool,
) -> Val[Html] {
  let (editor, send) = @rabbita.create_state_with_input(
    input=busy,
    init=(send, _) => {
      (
        LinkEditor::{
          path: context.path.to_string(),
          target: Loading,
          status: Editing,
        },
        request_api(
          "/api/link",
          body=ToJson::to_json(@tuzi.DirectoryRequest::{ path: context.path, }),
          send.map(result => LinkMsg::Loaded(result)),
        ),
      )
    },
    update=(state, busy, msg : LinkMsg, send) => {
      match msg {
        Rejected(error) => ({ ..state, status: Failed(error), }, @rabbita.none)
        _ if state.status is Submitting => (state, @rabbita.none)
        Loaded(result) => {
          guard state.target is Loading else { return (state, @rabbita.none) }
          let target : LinkTarget = match result {
            Ok(path) => Ready(path.to_string())
            Err(error) => Failed(error.message())
          }
          ({ ..state, target, }, @rabbita.none)
        }
        PathChanged(path) =>
          ({ ..state, path, status: Editing, }, @rabbita.none)
        TargetChanged(value) =>
          ({ ..state, target: Ready(value), status: Editing, }, @rabbita.none)
        Save => {
          guard !busy else { return (state, @rabbita.none) }
          guard !state.path.is_empty() &&
            state.target is Ready(target) &&
            !target.is_empty() else {
            return (
              {
                ..state,
                status: Failed("Enter the full link path and full target path"),
              },
              @rabbita.none,
            )
          }
          let operation = FileOperation::EditLink(
            source=context.path,
            destination=parse_user_path(state.path),
            target=parse_user_path(target),
          )
          (
            { ..state, status: Submitting, },
            emit(
              SubmitFiles([operation], Some(send.map(error => Rejected(error)))),
            ),
          )
        }
      }
    },
  )
  editor.view4(preview, panel, busy, (state, preview, content, busy) => {
    let rows = [
      info_input_row(
        id="link-path",
        label="Full link path:",
        value=state.path,
        error=if state.status is Failed(error) { error } else { "" },
        autofocus=true,
        read_only=busy,
        on_input=send.map(value => PathChanged(value)),
      ),
      info_input_row(
        id="link-target",
        label="Full target path:",
        value=if state.target is Ready(text) { text } else { "" },
        error=if state.target is Failed(error) { error } else { "" },
        loading=state.target is Loading,
        read_only=busy,
        on_input=send.map(value => TargetChanged(value)),
      ),
    ]
    information_view(
      [preview, ..context.fields_view(emit, rows), ..content],
      emit,
      tall~,
      submit=send(Save),
      disabled=busy || state.status is Submitting,
    )
  })
}
