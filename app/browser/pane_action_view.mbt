///|
fn pane_action_label(label : String, icon : Html) -> Html {
  fragment([
    span(class="tuzi-pane-action-text", label),
    span(class="tuzi-pane-action-icon", icon),
  ])
}
