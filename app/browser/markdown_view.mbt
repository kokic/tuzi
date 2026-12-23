///|
fn MarkdownView::label(self : MarkdownView) -> String {
  match self {
    Preview => "Preview"
    Code => "Code"
  }
}

///|
fn MarkdownView::icon(self : MarkdownView) -> Html {
  span(
    style=["display: inline-flex", "flex-shrink: 0"],
    attrs=@html.Attrs::build().aria_hidden("true"),
    @svg.svg(
      width=14,
      height=14,
      view_box="0 0 24 24",
      style=[
        "fill: none", "stroke: currentColor", "stroke-width: 1.8", "stroke-linecap: round",
        "stroke-linejoin: round",
      ],
      match self {
        Preview =>
          [
            @svg.path(d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12Z"),
            @svg.circle(cx=12, cy=12, r=3),
          ]
        Code => [@svg.path(d="m8 5-7 7 7 7m8-14 7 7-7 7m-3-17-2 20")]
      },
    ),
  )
}

///|
fn MarkdownContext::dialog(
  context : MarkdownContext,
  current : MarkdownView,
  content : MarkdownContent,
  send : Emit[MarkdownMsg],
) -> Html {
  let edit = match content {
    Loaded(document) => document.edit
    _ => Clean
  }
  let dirty = edit != Clean
  let saving = edit is Saving(_)
  modal(
    context.path.basename(),
    context.emit,
    size=Reading,
    closedby=if dirty { "none" } else { "any" },
    show_close=!dirty,
    back=send(Cancel),
    [
      @rui.tabs_root(
        value=current.label(),
        style=["flex: 1", "min-height: 0"],
        [
          @rui.tabs_list(
            aria_label="Markdown view",
            style=["flex-shrink: 0"],
            [Preview, Code].map(view => {
              let label = view.label()
              @rui.tabs_trigger(
                value=label,
                id="markdown-tab-\{label}",
                controls="markdown-panel-\{label}",
                selected=current == view,
                on_value_change=send.map(_ => ViewChanged(view)),
                [view.icon(), span(label)],
              )
            }),
          ),
          ..[Preview, Code].map(view => {
            let selected = current == view
            @rui.tabs_content(
              value=view.label(),
              id="markdown-panel-\{view.label()}",
              labelledby="markdown-tab-\{view.label()}",
              selected~,
              style=[
                "min-height: 0",
                "overflow: auto",
                "overscroll-behavior: contain",
                "padding: 12px",
                "border: 1px solid var(--rui-border)",
                "user-select: text",
                "overflow-wrap: anywhere",
                ..if selected && content is Loading {
                  ["display: flex", "flex-direction: column"]
                },
              ],
              if selected {
                context.content_view(view, content, send)
              } else {
                @html.nothing
              },
            )
          }),
        ],
      ),
      if edit is Draft(_, Some(error)) {
        @rui.alert(variant=Destructive, [
          @rui.alert_title("Unable to save Markdown"),
          @rui.alert_description(error),
        ])
      } else {
        @html.nothing
      },
      @rui.dialog_footer(style=["flex-shrink: 0"], [
        @rui.button(
          variant=Outline,
          type_="button",
          autofocus=true,
          disabled=saving,
          on_click=send(if dirty { Discard } else { Cancel }),
          if dirty {
            "Discard changes"
          } else {
            "Close"
          },
        ),
        @rui.button(
          type_="button",
          disabled=!dirty || saving,
          on_click=send(Save),
          if saving {
            "Saving…"
          } else {
            "Save"
          },
        ),
      ]),
    ],
  )
}

///|
#warnings("-alert_xss_vulnerable")
fn render_markdown_math(source : @markdown.MathSource) -> Html {
  let nodes = @katex.parse(
    source.tex,
    settings=@katex.Settings::make(display_mode=source.display),
  ) catch {
    error => return @html.span("Math error: \{error.to_repr()}")
  }
  // Only backend-generated markup is inserted; parsing keeps the untrusted policy.
  let markup = @katex_html.render(
    nodes,
    config=@katex_html.RenderConfig::make(display_mode=source.display),
  )
  @html.span(attrs=@html.Attrs::build().inner_html(markup), @html.nothing)
}

///|
fn MarkdownContext::content_view(
  context : MarkdownContext,
  view : MarkdownView,
  content : MarkdownContent,
  send : Emit[MarkdownMsg],
) -> Html {
  match content {
    Loading => centered_loading_view("Loading Markdown…")
    Failed(error) =>
      @rui.alert(variant=Destructive, [
        @rui.alert_title("Unable to load Markdown"),
        @rui.alert_description(error),
      ])
    Loaded(document) => {
      let draft = match document.edit {
        Clean => None
        Draft(text, _) | Saving(text) => Some(text)
      }
      match view {
        Preview => {
          let links = Map([])
          @html.div(
            id=context.root_id,
            attrs=markdown_preview_attributes(links, send),
            @markdown.markdown(
              draft.unwrap_or(document.original),
              render_math=render_markdown_math,
              escape_link=true,
              heading_anchors=false,
              transform_link=destination => {
                context.resolve_link(destination, links)
              },
            ),
          )
        }
        Code =>
          @rui.textarea(
            value=draft.unwrap_or(document.normalized),
            on_input=send.map(text => DraftChanged(text)),
            read_only=document.edit is Saving(_),
            attrs=@html.Attrs::build().aria_label("Markdown source"),
            style=[
              @presentation.CONTENT_FONT_STYLE,
              "height: 100%",
              "min-height: 0",
              "field-sizing: fixed",
              "resize: none",
              "font-size: var(--tuzi-code-size)",
              "line-height: 1.6",
            ],
          )
      }
    }
  }
}
