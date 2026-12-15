///|
fn dialog_view(model : Val[Model], emit : Emit[Msg]) -> Val[Html] {
  let activity = activity_dialog(model.map(model => model.jobs), emit)
  let session = session_preview_dialog(model, emit)
  model.view3(activity, session, (model, activity, session) => {
    let name_input = (title, prompt, input) => {
      name_dialog(title, prompt, input, model.dialog_error, emit)
    }
    match model.dialog {
      Nil => @html.nothing
      Help => help_dialog(emit)
      Activity => activity
      Bookmarks(side) => bookmarks_dialog(model.bookmarks, side, emit)
      Goto(context) => goto_dialog(context, model.dialog_error, emit)
      Progress(batch) => progress_dialog(batch, model.jobs, emit)
      TaskDetails(id) => task_details_dialog(model.jobs.items, id, emit)
      Info(context) => context.dialog([], emit, error=model.dialog_error)
      Markdown(context) => context.dialog(emit)
      TextPreview(context) => context.dialog(emit)
      SessionPreview(_) => session
      GitInfo(context) =>
        git_info_dialog(context, model.jobs, emit, error=model.dialog_error)
      DeleteConfirm(directory~, names~) =>
        destructive_confirm_dialog(
          "Delete \{names.length()} item(s)?",
          "The selected files and directories will be permanently deleted, including directory contents.",
          names.map(name => {
            (name, directory.join(Path("./\{name}")).to_string())
          }),
          emit,
        )
      BookmarkDeleteConfirm(path~, ..) =>
        destructive_confirm_dialog(
          "Delete bookmark?",
          "Only the bookmark will be removed. The directory and its files will be kept.",
          [("Bookmarked directory", path.to_string())],
          emit,
        )
      RenameInput(original~, input~, ..) =>
        name_input("Rename", "Rename \{original} to:", input)
      ZipInput(input~, level~, ..) =>
        zip_dialog(input, level, model.dialog_error, emit)
      UnzipInput(source~, input~) =>
        modal("Extract contents", emit, [
          @rui.item(
            @rui.item_content([
              @rui.item_title("Archive"),
              @rui.item_description(source.to_string()),
            ]),
          ),
          dialog_input(
            "Destination directory:",
            input,
            model.dialog_error,
            emit,
            description="Creates a new directory; existing directories are not overwritten. Relative paths start from the archive's directory. Use / as the path separator.",
          ),
          dialog_footer(emit, "Extract", Default, has_input=true),
        ])
      NewEntryInput(input~, ..) =>
        new_entry_dialog(input, model.dialog_error, emit)
      GitRenameInput(input~, ..) =>
        name_input("Rename branch", "New branch name:", input)
      GitConfirm(context~, action~, target~, description~, ..) =>
        destructive_confirm_dialog(
          "\{action}?",
          description,
          [
            ("Target", target),
            ("Repository", context.entry.path.dirname().to_string()),
          ],
          emit,
          action~,
          error=model.dialog_error,
        )
    }
  })
}

///|
fn destructive_confirm_dialog(
  title : String,
  description : String,
  items : Array[(String, String)],
  emit : Emit[Msg],
  action~ : String = "Delete",
  error~ : String = "",
) -> Html {
  modal(
    title,
    emit,
    description~,
    [
      ..if error.is_empty() {
        []
      } else {
        [
          @rui.alert(variant=Destructive, [
            @rui.alert_title("\{action} failed"),
            @rui.alert_description(task_output_view(error)),
          ]),
        ]
      },
      @rui.scroll_area(
        style=["height: auto", "max-height: 60dvh"],
        @rui.item_group(
          Map::from_iter(
            items
            .iter()
            .map(item => {
              let (label, detail) = item
              (
                detail,
                @rui.item(
                  @rui.item_content([
                    @rui.item_title(label),
                    @rui.item_description(detail),
                  ]),
                ),
              )
            }),
          ),
        ),
      ),
      dialog_footer(emit, action, Destructive),
    ],
  )
}
