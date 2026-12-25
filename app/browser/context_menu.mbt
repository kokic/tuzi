///|
fn Model::open_cursor_context_menu(model : Model) -> Cmd {
  guard model.cursor_ref() is Some(key) else { return @rabbita.none }
  let id = key.menu_id() + "-trigger"
  @cmd.custom_cmd(kind=AfterRender, _ => {
    guard @dom.document().get_element_by_id(id).to_option() is Some(trigger) else {
      return
    }
    trigger.scroll_into_view_with_options(
      block="nearest",
      inline="nearest",
      container="nearest",
    )
    dispatch_entry_context_menu(trigger)
  })
}

///|
extern "js" fn dispatch_entry_context_menu(trigger : @dom.Element) -> Unit =
  #| (trigger) => {
  #|   const rect = trigger.getBoundingClientRect();
  #|   trigger.dispatchEvent(new MouseEvent("contextmenu", {
  #|     bubbles: true,
  #|     cancelable: true,
  #|     button: 2,
  #|     clientX: rect.left + rect.width / 3,
  #|     clientY: rect.top + 8,
  #|   }));
  #| }

///|
priv enum MenuAction {
  OpenWith(String)
  File(FileAction)
}

///|
fn entry_menu_content(
  scope : @rui.ContextMenuScope,
  target : OpenTarget,
  openers : @tuzi.OpenRegistry?,
  emit : Emit[MenuAction],
  transfer_disabled~ : Bool,
) -> Html {
  let open_items = openers.map_or([], registry => {
    open_with_items(scope, target, registry, emit)
  })
  let root = target.path.dirname() == target.path
  let actions : Array[(String, String?, FileAction)] = [
    ..if !target.entry.is_link() {
      [
        ("Symbolic link to", None, CreateLinkToOtherPane),
        ("Copy to other pane", Some("c"), TransferSelection(Copy)),
        ("Move to other pane", Some("m"), TransferSelection(Move)),
        ("Rename to", Some("r"), RenameOpen),
      ]
    },
    ("Copy path", Some("y"), CopyPaths),
    ..if !target.entry.is_link() {
      [("Compress to ZIP", Some("z"), ZipOpen)]
    },
    ("Information", Some("i"), InfoOpen),
    ("New file or folder", Some("n"), NewEntryOpen),
  ]
  @rui.context_menu_content(
    scope,
    aria_label="File actions",
    [
      ..open_items,
      ..if !open_items.is_empty() {
        [@rui.context_menu_separator()]
      },
      ..actions.map(action => {
        let (label, shortcut, message) = action
        @rui.context_menu_item(
          scope,
          disabled=(
              transfer_disabled &&
              message is (TransferSelection(_) | CreateLinkToOtherPane)
            ) ||
            (
              root &&
              message
              is (TransferSelection(_)
              | CreateLinkToOtherPane
              | RenameOpen
              | ZipOpen)
            ),
          on_select=emit(File(message)),
          [
            span(label),
            ..shortcut.map_or([], key => [@rui.context_menu_shortcut(kbd(key))]),
          ],
        )
      }),
      @rui.context_menu_separator(),
      @rui.context_menu_item(
        scope,
        destructive=true,
        disabled=root,
        on_select=emit(File(DeleteOpen)),
        [span("Delete"), @rui.context_menu_shortcut(kbd("d"))],
      ),
    ],
  )
}
