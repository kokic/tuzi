///|
fn bookmarks_dialog(
  bookmarks : Val[Array[Path]],
  side : PaneSide,
  emit : Emit[Msg],
) -> Val[Html] {
  let (deleting, select) : (Val[Path?], _) = @rabbita.create_variable(None)
  let target = match side {
    Left => "left"
    Right => "right"
  }
  bookmarks.view2(deleting, (bookmarks, deleting) => {
    if deleting is Some(path) {
      let back = @rabbita.batch([select(_ => None), focus_dialog_page()])
      return destructive_confirm_dialog(
        "Delete bookmark?",
        "Only the bookmark will be removed. The directory and its files will be kept.",
        [("Bookmarked directory", path.to_string())],
        emit,
        @rabbita.batch([emit(BookmarkEvent(Remove(path))), back]),
        back~,
      )
    }
    modal(
      "Bookmarks",
      emit,
      size=Wide,
      description="Jump to a directory in the \{target} pane.",
      [
        if bookmarks.is_empty() {
          @rui.empty(
            @rui.empty_header([
              @rui.empty_title("No bookmarks yet"),
              @rui.empty_description(
                "Use Command → Bookmarks: Add Current Panel Path to add a directory.",
              ),
            ]),
          )
        } else {
          @rui.scroll_area(
            style=["height: auto", "max-height: 60dvh"],
            attrs=@html.Attrs::build().aria_label("Bookmarked directories"),
            @rui.item_group(
              Map::from_iter(
                bookmarks
                .iter()
                .map(path => {
                  let remove = @rabbita.batch([
                    select(_ => Some(path)),
                    focus_dialog_page(),
                  ])
                  (path.to_string(), bookmark_item(path, emit, remove))
                }),
              ),
            ),
          )
        },
        dialog_close_footer_view(),
      ],
    )
  })
}

///|
fn bookmark_item(path : Path, emit : Emit[Msg], remove : Cmd) -> Html {
  let label = if path == path.dirname() {
    path.to_string()
  } else {
    path.basename()
  }
  @rui.item(variant=ItemDefault, attrs=@html.Attrs::build().role("listitem"), [
    @rui.item_content(style=["min-width: 0"], [
      @rui.item_title(label),
      @rui.item_description(style=["overflow-wrap: anywhere"], path.to_string()),
    ]),
    @rui.item_actions([
      @rui.button(
        variant=Outline,
        size=Sm,
        attrs=@html.Attrs::build().aria_label("Jump to \{path}"),
        on_click=emit(BookmarkEvent(Jump(path))),
        "Jump",
      ),
      @rui.button(
        variant=Destructive,
        size=Sm,
        attrs=@html.Attrs::build().aria_label("Remove bookmark \{path}"),
        on_click=remove,
        "Delete",
      ),
    ]),
  ])
}
