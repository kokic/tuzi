///|
#derive(Eq)
priv enum FileForm {
  Rename(directory~ : Path, original~ : String)
  Zip(directory~ : Path, names~ : Array[String], initial~ : String)
  Unzip(source~ : Path)
  NewEntry(directory~ : Path)
}

///|
fn FileForm::initial_input(self : FileForm) -> String {
  match self {
    Rename(original~, ..) => original
    Zip(initial~, ..) => initial
    Unzip(source~) => {
      let name = source.basename()
      let stem = name
        .rev_split_once(".")
        .map_or(name, pair => pair.0.to_owned())
      let directory = if stem.is_empty() { "archive" } else { stem }
      source.dirname().join(Path("./\{directory}")).to_string()
    }
    NewEntry(..) => ""
  }
}

///|
fn Model::open_delete_dialog(
  model : Model,
  context : FileActionContext,
) -> Model {
  guard !context.items.is_empty() else { return model }
  model.open_dialog(DeleteConfirm(context.items.map(item => item.path)))
}

///|
fn Model::open_rename_dialog(
  model : Model,
  context : FileActionContext,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  guard context.items is [target] else {
    return (
      model,
      emit(Toast("Select one item to rename", None, @rui.ToastDefault)),
    )
  }
  guard !target.entry.is_link() else {
    return (
      model,
      emit(
        Toast(
          "Edit the link path and target in Information",
          None,
          @rui.ToastDefault,
        ),
      ),
    )
  }
  let form = FileForm::Rename(
    directory=target.path.dirname(),
    original=target.entry.name,
  )
  (model.open_dialog(FileForm(form)), @rabbita.none)
}

///|
fn Model::open_archive_dialog(
  model : Model,
  context : FileActionContext,
) -> Model {
  let items = context.items
  guard items is [first, ..] else { return model }
  let directory = first.path.dirname()
  let form = FileForm::Zip(
    directory~,
    names=items.map(item => item.entry.name),
    initial=default_archive_name(items.map(item => item.entry), directory),
  )
  model.open_dialog(FileForm(form))
}

///|
fn Model::open_new_entry_dialog(model : Model, directory : Path) -> Model {
  model.open_dialog(FileForm(NewEntry(directory~)))
}
