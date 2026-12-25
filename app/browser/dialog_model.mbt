///|
#derive(Eq)
priv enum Dialog {
  Nil
  Help
  Filter
  Activity
  Bookmarks(PaneSide)
  Goto(PaneSide, Path)
  TaskDetails(TaskRef)
  Info(Path, Entry)
  Markdown(Path, PaneSide, String?)
  TextPreview(Path)
  SessionPreview(Path)
  FileForm(FileForm)
  DeleteConfirm(Array[Path])
  Progress(ProgressBatch)
}

///|
// Only a new opening changes identity, even when it targets the same file.
fn Model::open_dialog(model : Model, dialog : Dialog) -> Model {
  { ..model, dialog, dialog_id: model.dialog_id + 1, }
}

///|
fn Model::close_dialog(model : Model) -> Model {
  { ..model, dialog: Nil, }
}
