///|
const FontSample : String =
  #|天地玄黄，宇宙洪荒。
  #|The quick brown fox jumps over the lazy dog.
  #|ABCDEFGHIJKLMNOPQRSTUVWXYZ
  #|abcdefghijklmnopqrstuvwxyz
  #|0123456789 !?.,:;()[]{}"

///|
// Replace the document rule before starting the loads. Neither closing the
// preview nor completing an older request can change a newer declaration.
fn preview_font_resource(
  family : String,
  path : Path,
) -> @rabbita.Resource[Unit] {
  @rabbita.create_resource(inject => {
    @cmd.custom_cmd(scheduler => {
      let document = @dom.document()
      guard document.get_head() is Some(head) else {
        return scheduler.add(
          inject(Err(Failure("Document head is unavailable"))),
        )
      }
      let style = document.create_element("style")
      style.set_attribute("id", "tuzi-preview-font")
      let css = "@font-face { font-family: '\{family}'; src: url(\"\{path.file_url()}\"); }"
      style.append_child(document.create_text_node(css).as_node())
      if head.query_selector("style#tuzi-preview-font") is Some(previous) {
        head.replace_child(style.as_node(), previous.as_node())
      } else {
        head.append_child(style.as_node())
      }
      scheduler.add(
        @rabbita.attempt(result => inject(result), () => {
          ignore(
            @async.all([
              () => load_font_family(family),
              () => load_font_family("tuzi-notdef"),
            ]),
          )
        }),
      )
    })
  })
}

///|
async fn load_font_family(family : String) -> Unit {
  let fonts : @js.Value = @dom.Document::from(@dom.document()).get_with_string(
    "fonts",
  )
  guard !fonts.is_undefined() else { fail("Font loading is unavailable") }
  let loading : @js.Promise[FixedArray[@js.Value]] = fonts.apply_with_string(
    "load",
    ["16px '\{family}'"],
  )
  // FontFaceSet.load also resolves when the document has no matching face.
  guard !loading.wait().is_empty() else { fail("No matching font: \{family}") }
}

///|
fn font_preview(id : Int32, path : Path) -> Val[Html] {
  let family = "tuzi-font-preview-\{id}"
  let (text, set_text) = @rabbita.create_variable(FontSample)
  let status = preview_font_resource(family, path)
  let input_id = "font-preview-text-\{id}"
  status.view2(text, (status, text) => {
    div(
      style=["margin-bottom: 12px"],
      match status {
        Pending => centered_loading_view("Loading font…")
        Failed(error) =>
          file_preview_error_view("Unable to load font", error.to_string())
        Loaded(_) =>
          div([
            @rui.field([
              @rui.field_label(for_=input_id, "Preview text"),
              @rui.textarea(
                id=input_id,
                value=text,
                rows=5,
                placeholder="Type text to preview this font…",
                on_input=set_text.map(value => _ => value),
                style=[
                  @presentation.preview_font_style(family),
                  "font-size: var(--tuzi-font-preview-size)",
                  "font-weight: var(--tuzi-weight-ui)",
                  "font-style: normal",
                  "font-synthesis: none",
                  "line-height: 1.6",
                  "white-space: pre-wrap",
                  "max-height: 45dvh",
                  "overflow-y: auto",
                ],
              ),
            ]),
            p(
              style=[
                "margin: 12px 0 0", "font-size: var(--tuzi-secondary-size)", "color: var(--rui-muted-foreground)",
              ],
              "Crossed boxes indicate characters missing from this font.",
            ),
          ])
      },
    )
  })
}
