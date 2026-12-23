///|
fn dialog_input(
  prompt : String,
  input : String,
  error : String,
  on_input : Emit[String],
  submit : Cmd,
  description? : String,
) -> Html {
  form(on_submit=submit, [
    text_input_field_view(
      id="dialog-input",
      label=prompt,
      value=input,
      error~,
      description?,
      autofocus=true,
      on_input~,
    ),
  ])
}

///|
fn FileForm::view(
  self : FileForm,
  state : FileFormState,
  busy : Bool,
  send : Emit[FileFormMsg],
  emit : Emit[Msg],
) -> Html {
  let submit = send(Submit)
  let on_input = send.map(input => Input(input))
  let error = if state.status is Failed(message) { message } else { "" }
  fn field(prompt : String) -> Html {
    dialog_input(prompt, state.input, error, on_input, submit)
  }
  fn confirm(label : String) -> Html {
    dialog_confirm_footer_view(label~, on_confirm=submit, disabled=busy)
  }
  match self {
    Rename(original~, ..) =>
      modal("Rename", emit, submit~, [
        field("Rename \{original} to:"),
        confirm("OK"),
      ])
    Zip(..) =>
      modal("Compress to ZIP", emit, submit~, [
        @rui.field_group([
          field("Archive name:"),
          zip_level_field(state.level, send),
        ]),
        confirm("Compress"),
      ])
    Unzip(source~) =>
      modal("Extract contents", emit, submit~, [
        @rui.item(
          @rui.item_content([
            @rui.item_title("Archive"),
            @rui.item_description(source.to_string()),
          ]),
        ),
        dialog_input(
          "Destination directory:",
          state.input,
          error,
          on_input,
          submit,
          description="Creates a new directory; existing directories are not overwritten. Relative paths start from the archive's directory. Use / as the path separator.",
        ),
        confirm("Extract"),
      ])
    NewEntry(..) =>
      modal("New file or folder", emit, submit~, [
        field("Name:"),
        @rui.dialog_footer([
          dialog_keyboard_hint_view("create folder"),
          dialog_close_button("Cancel"),
          @rui.button(
            variant=Outline,
            disabled=busy,
            on_click=send(CreateFile),
            "File",
          ),
          @rui.button(disabled=busy, on_click=submit, "Folder"),
        ]),
      ])
  }
}

///|
fn zip_level_field(level : Int32, send : Emit[FileFormMsg]) -> Html {
  @rui.field([
    @rui.field_label(for_="zip-level", "Compression level:"),
    @rui.native_select(
      id="zip-level",
      value=level.to_string(),
      wrapper_style=["width: 100%"],
      attrs=@html.Attrs::build().aria_describedby("zip-level-description"),
      on_change=send.map(value => LevelChanged(value)),
      [0, 1, 2, 3, 4, 5, 6, 7, 8, 9].map(option => {
        @rui.native_select_option(
          value=option.to_string(),
          selected=option == level,
          match option {
            0 => "0 — No compression"
            1 => "1 — Fastest"
            6 => "6 — Normal (default)"
            9 => "9 — Maximum compression"
            _ => option.to_string()
          },
        )
      }),
    ),
    @rui.field_description(
      id="zip-level-description",
      "Higher levels favor smaller files over speed. Already-compressed file types are stored without recompression.",
    ),
  ])
}
