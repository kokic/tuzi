///|
fn information_view(
  content : Array[Html],
  emit : Emit[Msg],
  tall~ : Bool,
  submit? : Cmd,
  disabled~ : Bool = false,
) -> Html {
  modal(
    "Information",
    emit,
    size=WideScroll(tall~),
    submit?=if disabled { None } else { submit },
    [
      dialog_body(content),
      if submit is Some(command) {
        @rui.dialog_footer(style=["flex-shrink: 0"], [
          dialog_close_button("Close"),
          @rui.button(on_click=command, disabled~, "Save"),
        ])
      } else {
        dialog_close_footer_view()
      },
    ],
  )
}

///|
fn InfoContext::image_view(context : InfoContext) -> Html {
  div(
    style=[
      "display: flex", "justify-content: center", "padding: 12px", "margin-bottom: 12px",
      "background: var(--rui-muted)",
    ],
    [
      @html.img(
        src=context.path.image_url(),
        alt="Image preview unavailable: \{context.entry.name}",
        title=context.entry.name,
        decoding="async",
        style=[
          "display: block", "max-width: 100%", "max-height: 45dvh", "object-fit: contain",
        ],
      ),
    ],
  )
}
