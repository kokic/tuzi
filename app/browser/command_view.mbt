///|
const CommandDialogId : String = "tuzi-command-dialog"

///|
#derive(Eq)
priv enum CommandDialogMsg {
  ViewBookmarks
  FilterFiles
  Closed
}

///|
fn global_command_view(emit : Emit[Msg]) -> Val[Html] {
  let (_, send) = @rabbita.create_state(CommandDialogMsg::Closed, update=(
    pending,
    msg,
    _,
  ) => {
    let action = match (msg, pending) {
      (Closed, ViewBookmarks) => emit(BookmarkEvent(Open))
      (Closed, FilterFiles) => emit(FilterOpen)
      _ => @rabbita.none
    }
    (msg, action)
  })
  @rui.command_dialog(
    id=CommandDialogId,
    on_close=_ => send(Closed),
    aria_label="Command",
    style=["width: min(40rem, calc(100vw - 2rem))"],
    attrs=@html.Attrs::build().on_keydown(event => {
      event.stop_propagation()
      @rabbita.none
    }),
    scope => {
      @html.fragment([
        search_input(
          Command(scope),
          label="Search commands",
          placeholder="Type a command…",
        ),
        @rui.command_list(
          scope~,
          style=["max-height: min(28rem, calc(100dvh - 6rem))"],
          [
            @rui.command_empty(scope~, "No matching commands."),
            @rui.command_group(scope~, heading="Bookmarks", [
              command_action_item(
                scope~,
                "Bookmarks: Add Current Panel Path",
                emit(BookmarkEvent(AddCurrent)),
              ),
              command_action_item(
                scope~,
                "Bookmarks: View All",
                send(ViewBookmarks),
              ),
            ]),
            @rui.command_separator(),
            @rui.command_group(
              scope~,
              [
                command_action_item(
                  scope~,
                  "View: Filter Files",
                  send(FilterFiles),
                ),
                command_action_item(
                  scope~,
                  "View: Synchronize to Current Panel Path",
                  emit(SyncPanePath),
                ),
                command_action_item(
                  scope~,
                  "Contribution: New issue",
                  open_new_tab("https://github.com/kokic/tuzi/issues/new"),
                ),
                @rui.command_separator(),
                ..navigation_links.map(link => {
                  command_action_item(
                    scope~,
                    link.label,
                    open_new_tab(link.url),
                  )
                }),
              ],
            ),
          ],
        ),
      ])
    },
  )
}

///|
fn command_action_item(
  scope~ : @rui.CommandScope,
  label : String,
  action : Cmd,
) -> Html {
  @rui.command_item(scope~, value=label, on_click=action, label)
}
