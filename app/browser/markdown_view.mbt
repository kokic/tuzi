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
fn MarkdownContext::dialog(context : MarkdownContext, emit : Emit[Msg]) -> Html {
  let (dirty, saving, save_error) = match context.content {
    Loaded(Ok(document)) =>
      (document.draft is Some(_), document.saving, document.save_error)
    _ => (false, false, None)
  }
  modal(
    context.path.basename(),
    emit,
    size=Reading(tall=false),
    closedby=if dirty { "none" } else { "any" },
    show_close=!dirty,
    style=[
      "height: min(780px, calc(100dvh - 32px))", "max-height: calc(100dvh - 32px)",
      "display: flex", "flex-direction: column", "overflow: hidden",
    ],
    [
      @rui.tabs_root(
        value=context.view.label(),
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
                selected=context.view == view,
                on_value_change=emit.map(_ => MarkdownEvent(ViewChanged(view))),
                style=[@presentation.UI_FONT_STYLE],
                [view.icon(), span(label)],
              )
            }),
          ),
          ..[Preview, Code].map(view => {
            let selected = context.view == view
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
                ..if selected && context.content is Loading {
                  ["display: flex", "flex-direction: column"]
                },
              ],
              if selected {
                context.content_view(emit)
              } else {
                @html.nothing
              },
            )
          }),
        ],
      ),
      if save_error is Some(error) {
        @rui.alert(variant=Destructive, [
          @rui.alert_title("Unable to save Markdown"),
          @rui.alert_description(error),
        ])
      } else {
        @html.nothing
      },
      @rui.dialog_footer(style=["flex-shrink: 0"], [
        dialog_close_button(
          if dirty {
            "Discard changes"
          } else {
            "Close"
          },
          autofocus=true,
          disabled=saving,
        ),
        @rui.button(
          type_="button",
          style=[@presentation.UI_FONT_STYLE],
          disabled=!dirty || saving,
          on_click=emit(MarkdownEvent(Save(context.id))),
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
  emit : Emit[Msg],
) -> Html {
  match context.content {
    Loading => centered_loading_view("Loading Markdown…")
    Loaded(Err(error)) =>
      @rui.alert(variant=Destructive, [
        @rui.alert_title("Unable to load Markdown"),
        @rui.alert_description(error),
      ])
    Loaded(Ok(document)) =>
      match context.view {
        Preview =>
          @html.div(
            id="markdown-document-\{context.id}",
            @markdown.markdown(
              document.draft.unwrap_or(document.original),
              render_math=render_markdown_math,
              escape_link=true,
              heading_anchors=false,
              transform_link=destination => context.resolve_link(destination),
              link_attrs=destination => {
                context.link_attributes(destination, emit)
              },
            ),
          )
        Code =>
          @rui.textarea(
            value=document.draft.map_or_else(
              () => markdown_editor_text(document.original),
              text => text,
            ),
            on_input=emit.map(text => {
              MarkdownEvent(DraftChanged(context.id, text))
            }),
            read_only=document.saving,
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
