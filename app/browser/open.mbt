///|
fn Model::open_default(
  model : Model,
  target : OpenTarget,
  emit : Emit[Msg],
  fragment? : String,
) -> (Model, Cmd) {
  guard model.openers is Some(registry) else { return (model, @rabbita.none) }
  guard target.entry.kind is Ok(kind) else {
    return (
      model,
      emit(
        Toast(
          "Cannot open entry",
          Some(target.entry.kind.unwrap_err().message),
          @rui.ToastDestructive,
        ),
      ),
    )
  }
  let association = registry.for_entry(target.entry.name, is_dir=kind.is_dir())
  model.execute_opener(target, association.default_opener, emit, fragment?)
}

///|
fn Model::execute_opener(
  model : Model,
  target : OpenTarget,
  id : String,
  emit : Emit[Msg],
  fragment? : String,
) -> (Model, Cmd) {
  guard model.openers is Some(registry) &&
    registry.openers.get(id) is Some(opener) else {
    return (model, @rabbita.none)
  }
  if target.unavailable_reason(opener.action) is Some(reason) {
    return (
      model,
      emit(Toast("Cannot open entry", Some(reason), @rui.ToastDestructive)),
    )
  }
  let association = registry.for_entry(
    target.entry.name,
    is_dir=target.entry.is_dir(),
  )
  guard association.openers.contains(id) else { return (model, @rabbita.none) }
  let model = model.close_dialog()
  match opener.action {
    Browse => model.navigate_to_directory(target.pane, target.path)
    Dialog(kind) =>
      match kind {
        Markdown =>
          (
            model.open_dialog(Markdown(target.path, target.pane, fragment)),
            @rabbita.none,
          )
        Text => (model.open_dialog(TextPreview(target.path)), @rabbita.none)
        Session =>
          (model.open_dialog(SessionPreview(target.path)), @rabbita.none)
        Font | Image =>
          (model.open_dialog(Info(target.path, target.entry)), @rabbita.none)
      }
    Browser => (model, open_new_tab(target.path.file_url()))
    ExtractZip =>
      (model.open_dialog(FileForm(Unzip(source=target.path))), @rabbita.none)
    External =>
      (
        model,
        request_api(
          "/api/open",
          body=ToJson::to_json(@tuzi.OpenRequest::{
            path: target.path,
            opener: id,
          }),
          (result : Result[Unit, RequestFailure]) => {
            match result {
              Ok(_) => @rabbita.none
              Err(error) =>
                emit(
                  Toast(
                    opener.label + " failed",
                    Some(error.message()),
                    @rui.ToastDestructive,
                  ),
                )
            }
          },
        ),
      )
  }
}

///|
fn open_new_tab(url : String) -> Cmd {
  @rabbita.effect(() => {
    let window = @dom.Window::from(@dom.window())
    let opened : @js.Value = window.apply_with_string("open", [
      url, "_blank", "noopener",
    ])
    ignore(opened)
  })
}
