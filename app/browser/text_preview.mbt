///|
fn[T : Eq] file_preview_resource(
  path : Path,
  parse : (String) -> Result[T, String],
) -> @rabbita.Resource[T] {
  @rabbita.create_resource(inject => {
    @rabbita.perform(result => inject(result), () => {
      fetch_file_text(path).bind(parse).map_err(message => Failure(message))
    })
  })
}

///|
fn file_preview_error_view(title : String, error : Error) -> Html {
  let message = match error {
    Failure(message) => message
    _ => error.to_string()
  }
  @rui.alert(variant=Destructive, [
    @rui.alert_title(title),
    @rui.alert_description(message),
  ])
}
