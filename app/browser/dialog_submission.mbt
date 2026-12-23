///|
#derive(Eq)
priv struct FileFormState {
  input : String
  level : Int32
  status : FileFormStatus
}

///|
#derive(Eq)
priv enum FileFormStatus {
  Editing
  Submitting
  Failed(String)
}

///|
priv enum FileFormMsg {
  Input(String)
  LevelChanged(String)
  Submit
  CreateFile
  Rejected(String)
}

///|
fn FileForm::operation(
  self : FileForm,
  state : FileFormState,
  create_file~ : Bool,
) -> Result[FileOperation, String] {
  let input = state.input
  guard !input.is_empty() else {
    return Err(
      if self is Unzip(..) {
        "Destination directory is required"
      } else {
        "Name is required"
      },
    )
  }
  match self {
    Rename(directory~, original~) =>
      Ok(Rename(source=directory.join(Path("./\{original}")), new_name=input))
    Zip(directory~, names~, ..) => {
      guard names.all(@tuzi.is_valid_archive_name) else {
        return Err("A selected entry has an invalid archive name")
      }
      Ok(Zip(directory~, names~, output_name=input, level=state.level))
    }
    Unzip(source~) => {
      let destination = source.dirname().resolve(parse_user_path(input)) catch {
          error => return Err(error.to_string())
        }
      Ok(Unzip(source~, destination~))
    }
    NewEntry(directory~) =>
      if create_file {
        Ok(CreateFile(parent=directory, name=input))
      } else {
        Ok(Mkdir(parent=directory, name=input))
      }
  }
}

///|
fn file_form_dialog(
  form : FileForm,
  busy : Val[Bool],
  emit : Emit[Msg],
) -> Val[Html] {
  let (state, send) = @rabbita.create_state_with_input(
    input=busy,
    init=(_, _) => {
      (
        FileFormState::{
          input: form.initial_input(),
          level: 6,
          status: Editing,
        },
        @rabbita.none,
      )
    },
    update=(state, busy, message : FileFormMsg, send) => {
      match message {
        Rejected(error) => ({ ..state, status: Failed(error), }, @rabbita.none)
        _ if state.status is Submitting => (state, @rabbita.none)
        Input(input) => ({ ..state, input, status: Editing, }, @rabbita.none)
        LevelChanged(value) => {
          let level = @string.parse_int(value, radix=10) catch {
            _ => return (state, @rabbita.none)
          }
          guard level >= 0 && level <= 9 else { return (state, @rabbita.none) }
          ({ ..state, level, status: Editing, }, @rabbita.none)
        }
        Submit | CreateFile => {
          guard !busy else { return (state, @rabbita.none) }
          match form.operation(state, create_file=message is CreateFile) {
            Err(error) => ({ ..state, status: Failed(error), }, @rabbita.none)
            Ok(operation) => {
              let reject = send.map(error => Rejected(error))
              (
                { ..state, status: Submitting, },
                emit(SubmitFiles([operation], Some(reject))),
              )
            }
          }
        }
      }
    },
  )
  state.view2(busy, (state, busy) => {
    form.view(state, busy || state.status is Submitting, send, emit)
  })
}
