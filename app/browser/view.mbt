///|
fn Model::view(
  model : Model,
  emit : Emit[Msg],
  dialog~ : Html,
  toaster~ : Html,
  panes~ : Html,
) -> Html {
  let app = div(
    id="tuzi",
    attrs=@html.Attrs::build().data_set("tuzi-theme", model.theme.to_string()),
    [
      div(
        class="tuzi-application",
        [
          ..match model.startup {
            Starting => [centered_loading_view("Connecting to server…")]
            StartupFailed(error) =>
              [
                @rui.empty(attrs=@html.Attrs::build().role("alert"), [
                  @rui.empty_header([
                    @rui.empty_title("Unable to connect to server"),
                    @rui.empty_description(error),
                  ]),
                  @rui.empty_content(
                    @rui.button(
                      variant=Outline,
                      on_click=emit(BaseRetry),
                      "Retry connection",
                    ),
                  ),
                ]),
              ]
            Started => [model.toolbar_view(emit), panes]
          },
          dialog,
        ],
      ),
      toaster,
    ],
  )
  // Keep the library's inline defaults outside the app's CSS palette.
  @rui.theme(mode=color_mode(model.theme), style=["display: contents"], app)
}

///|
fn color_mode(theme : Theme) -> @rui.ColorMode {
  match theme {
    Light => Light
    Dark => Dark
  }
}
