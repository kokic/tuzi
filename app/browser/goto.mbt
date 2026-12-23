///|
#derive(Eq)
priv struct GotoState {
  input : String
  request_id : Int32
  status : GotoStatus
}

///|
#derive(Eq)
priv enum GotoStatus {
  Editing
  Opening
  Failed(String)
}

///|
priv enum GotoMsg {
  Input(String)
  Submit
  Loaded(Int32, Path, Result[Array[Entry], RequestFailure])
}

///|
fn goto_dialog(
  pane : PaneSide,
  directory : Path,
  appearance : Val[EntryAppearance],
  emit : Emit[Msg],
) -> Val[Html] {
  let input = directory.to_string()
  let initial : GotoState = { input, request_id: 0, status: Editing, }
  let (state, send) = @rabbita.create_state_with_input(
    input=appearance,
    init=(_, _) => (initial, @rabbita.none),
    update=(state, appearance, msg : GotoMsg, send) => {
      let fail = message => {
        ({ ..state, status: Failed(message), }, @rabbita.none)
      }
      match msg {
        Input(input) => ({ ..state, input, status: Editing, }, @rabbita.none)
        Submit => {
          guard state.status != Opening else { return (state, @rabbita.none) }
          guard !state.input.is_empty() else {
            return fail("Directory path is required")
          }
          let path = directory.resolve(parse_user_path(state.input)) catch {
            error => return fail(error.to_string())
          }
          let request_id = state.request_id + 1
          let include_markers = appearance != Plain
          let request = @tuzi.ListingRequest::{ path, include_markers, }
          (
            { ..state, request_id, status: Opening, },
            request_api("/api/list", body=ToJson::to_json(request), result => {
              send(Loaded(request_id, path, result))
            }),
          )
        }
        Loaded(request_id, path, result) => {
          guard state.status == Opening && state.request_id == request_id else {
            return (state, @rabbita.none)
          }
          match result {
            Err(error) => fail(error.message())
            Ok(entries) => (state, emit(GotoLoaded(pane, path, entries)))
          }
        }
      }
    },
  )
  state.view(state => {
    let submit = send(Submit)
    let pending = state.status == Opening
    let error = if state.status is Failed(message) { message } else { "" }
    modal("Go to directory", emit, submit~, [
      dialog_input(
        "Directory path:",
        state.input,
        error,
        send.map(input => Input(input)),
        submit,
        description="Enter an absolute path or a path relative to \{directory}. Use / as the path separator.",
      ),
      dialog_confirm_footer_view(
        label=if pending { "Opening…" } else { "Go" },
        on_confirm=submit,
        disabled=pending,
      ),
    ])
  })
}
