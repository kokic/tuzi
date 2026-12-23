///|
const DialogId : String = "tuzi-dialog"

///|
const DialogTitleId : String = "tuzi-dialog-title"

///|
const DialogDescriptionId : String = "tuzi-dialog-description"

///|
priv enum ModalSize {
  Small
  Wide
  WideScroll(tall~ : Bool)
  Reading
}

///|
// Several openings may coalesce into one render, including one that ends closed.
fn show_dialog() -> Cmd {
  @cmd.custom_cmd(kind=AfterRender, _ => {
    if @dom.document().get_element_by_id(DialogId).to_option() is Some(element) &&
      element.to_html_dialog_element() is Some(dialog) &&
      !dialog.open() {
      dialog.show_modal()
    }
  })
}

///|
fn modal(
  title : String,
  emit : Emit[Msg],
  children : Array[Html],
  size~ : ModalSize = Small,
  description? : String,
  closedby? : String,
  show_close~ : Bool = true,
  submit? : Cmd,
  back? : Cmd,
  prevent_cancel~ : Bool = false,
) -> Html {
  let dismiss = back.unwrap_or(emit(DialogCancel))
  let attrs = @html.Attrs::build()
    .aria_labelledby(DialogTitleId)
    .on_keydown(event => handle_dialog_keyboard_event(event, submit))
    .on_submit(event => {
      // Native close is queued. Retire the route before a pending navigation
      // can complete, but leave ordinary input forms to their own handlers.
      guard event.target().to_element() is Some(form) &&
        form.get_attribute("method") == Some("dialog") else {
        return @rabbita.none
      }
      if back is Some(_) {
        event.prevent_default()
      }
      dismiss
    })
  if description is Some(_) {
    ignore(attrs.aria_describedby(DialogDescriptionId))
  }
  let flex_column = [
    "max-height: calc(100dvh - 32px)", "display: flex", "flex-direction: column",
    "overflow: hidden",
  ]
  @rui.dialog(
    id=DialogId,
    attrs~,
    closedby?,
    show_close~,
    on_cancel=if prevent_cancel { @rabbita.none } else { dismiss },
    on_close=_ => emit(DialogCancel),
    style=[
      "overflow-wrap: anywhere",
      ..match size {
        Small => []
        Wide => ["width: min(640px, calc(100% - 2rem))"]
        WideScroll(tall~) =>
          [
            "width: min(640px, calc(100% - 2rem))",
            ..if tall {
              ["height: calc(100dvh - 32px)"]
            } else {
              []
            },
            ..flex_column,
          ]
        Reading =>
          [
            "width: 960px", "max-width: calc(100vw - 32px)", "height: min(780px, calc(100dvh - 32px))",
            ..flex_column,
          ]
      },
    ],
    [
      @rui.dialog_header(
        style=["flex-shrink: 0"],
        [
          @rui.dialog_title(id=DialogTitleId, title),
          ..description.map_or([], description => {
            [@rui.dialog_description(id=DialogDescriptionId, description)]
          }),
        ],
      ),
      ..children,
    ],
  )
}

///|
fn dialog_body(children : Array[Html]) -> Html {
  div(class="tuzi-dialog-body", children)
}

///|
fn dialog_close_button(
  label : String,
  autofocus~ : Bool = false,
  disabled~ : Bool = false,
) -> Html {
  form(method_="dialog", [
    @rui.button(variant=Outline, type_="submit", autofocus~, disabled~, label),
  ])
}

///|
fn dialog_keyboard_hint_view(action : String) -> Html {
  p(class="tuzi-dialog-hint", [
    kbd("Enter"),
    span(" to \{action} · "),
    kbd("Esc"),
    span(" to cancel"),
  ])
}

///|
fn dialog_confirm_footer_view(
  label~ : String,
  on_confirm~ : Cmd,
  variant~ : @rui.ButtonVariant = Default,
  autofocus~ : Bool = false,
  disabled~ : Bool = false,
) -> Html {
  @rui.dialog_footer([
    dialog_keyboard_hint_view("confirm"),
    dialog_close_button("Cancel"),
    @rui.button(variant~, autofocus~, disabled~, on_click=on_confirm, label),
  ])
}

///|
fn dialog_close_footer_view(
  label~ : String = "Close",
  actions~ : Array[Html] = [],
) -> Html {
  @rui.dialog_footer(
    style=["flex-shrink: 0"],
    [..actions, dialog_close_button(label, autofocus=true)],
  )
}
