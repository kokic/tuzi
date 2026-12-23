///|
fn[T : Eq] file_preview_resource(
  path : Path,
  parse : (String) -> Result[T, String],
) -> Val[Result[T, String]?] {
  // Deliver to the owning store before parsing. A disposed preview drops the
  // response without decoding a session it can no longer display.
  let (content, _) = @rabbita.create_state_with_init(
    init=send => {
      (
        None,
        @rabbita.perform(result => send(result), () => fetch_file_text(path)),
      )
    },
    update=(_, result, _) => (Some(result.bind(parse)), @rabbita.none),
  )
  content
}

///|
fn file_preview_error_view(title : String, message : String) -> Html {
  @rui.alert(variant=Destructive, [
    @rui.alert_title(title),
    @rui.alert_description(message),
  ])
}
