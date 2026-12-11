///|
#derive(Eq)
priv enum TextPreviewContent {
  Loading
  Loaded(Result[String, String])
}

///|
#derive(Eq)
priv struct TextPreviewContext {
  id : Int32
  path : Path
  content : TextPreviewContent
}

///|
fn Model::open_text_preview(
  model : Model,
  path : Path,
  emit : Emit[Msg],
) -> (Model, Cmd) {
  let id = model.dialog_revision + 1
  (
    {
      ..model,
      dialog: TextPreview({ id, path, content: Loading, }),
      dialog_error: "",
    },
    @rabbita.perform(result => emit(TextPreviewLoaded(id, result)), () => {
      fetch_file_text(path)
    }),
  )
}

///|
fn Model::receive_text_preview(
  model : Model,
  id : Int32,
  result : Result[String, String],
) -> Model {
  guard model.dialog is TextPreview(context) && context.id == id else {
    return model
  }
  { ..model, dialog: TextPreview({ ..context, content: Loaded(result), }), }
}
