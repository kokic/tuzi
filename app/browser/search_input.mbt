///|
priv enum SearchInput {
  Command(@rui.CommandScope)
  Controlled(value~ : String, on_input~ : Emit[String], attrs~ : @html.Attrs)
}

///|
fn search_input(
  source : SearchInput,
  label~ : String,
  placeholder~ : String,
) -> Html {
  div(
    class="search-input",
    match source {
      Command(scope) =>
        @rui.command_input(
          scope~,
          aria_label=label,
          placeholder~,
          style=[
            "width: 100%", "gap: inherit", "margin: 0", "padding: 0", "border: 0",
            "background: transparent",
          ],
          input_style=[@presentation.CONTENT_FONT_STYLE],
        )
      Controlled(value~, on_input~, attrs~) =>
        fragment([
          @rui.ui_search_icon(),
          @rui.input(
            value~,
            on_input~,
            placeholder~,
            autofocus=true,
            auto_complete="off",
            attrs=attrs.aria_label(label),
            style=[
              "background: transparent",
              "border: 0",
              "padding: 0",
              "box-shadow: none",
              "height: auto",
              @presentation.CONTENT_FONT_STYLE,
            ],
          ),
        ])
    },
  )
}
