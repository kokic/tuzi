///|
fn text_preview_dialog(path : Path, emit : Emit[Msg]) -> Val[Html] {
  file_preview_resource(path, text => Ok(text)).view(status => {
    modal(path.basename(), emit, size=Reading, [
      @rui.scroll_area(
        orientation=Horizontal,
        attrs=@html.Attrs::build().aria_label("Text preview"),
        style=[
          "height: auto",
          "flex: 1",
          "min-height: 0",
          "overflow-y: auto",
          "padding: 12px",
          "border: 1px solid var(--rui-border)",
          "user-select: text",
          ..if status is Pending {
            ["display: flex", "flex-direction: column"]
          },
        ],
        match status {
          Pending => centered_loading_view("Loading text…")
          Failed(error) => file_preview_error_view("Unable to load text", error)
          Loaded(source) =>
            @html.pre(
              style=[
                @presentation.CONTENT_FONT_STYLE,
                "margin: 0",
                "white-space: pre",
                "overflow-wrap: normal",
                "font-size: var(--tuzi-code-size)",
                "line-height: 1.6",
              ],
              source,
            )
        },
      ),
      dialog_close_footer_view(),
    ])
  })
}
