///|
#derive(Eq)
priv struct EntryRow {
  directory : Path
  row : Int32
  entry : Entry
  selected : Bool
  is_cursor : Bool
  transfer_disabled : Bool
}

///|
fn pane_rows(
  pane : Val[Pane],
  other_path : Val[Path],
  idx : PaneSide,
  view_id : Int32,
  emit : Emit[Msg],
  appearance : EntryAppearance,
  openers : @tuzi.OpenRegistry?,
) -> Val[Html] {
  let rows = pane
    .map2(other_path, (pane, other_path) => {
      let entries = pane.entries
      @vector.Vector::from_array(
        entries.mapi((row, entry) => EntryRow::{
          directory: pane.path,
          row,
          entry,
          selected: pane.selected.contains(entry.name),
          is_cursor: Some(entry.name) == pane.cursor,
          transfer_disabled: pane.path == other_path,
        }),
      )
    })
    .assoc_by(
      (name, row) => {
        let key : EntryRef = { pane: idx, view_id, name, }
        let id = key.dom_id()
        let menu = row.switch_by(
          row => entry_context_menu(row, key, emit, appearance, openers),
          by=row => {
            ToJson::to_json(
              (
                row.directory,
                row.row,
                row.entry,
                row.selected,
                row.transfer_disabled,
              ),
            ).stringify()
          },
        )
        menu.map2(row, (menu, row) => {
          let row_class = match (row.is_cursor, row.selected) {
            (true, true) => "entry-row is-cursor is-selected"
            (true, false) => "entry-row is-cursor"
            (false, true) => "entry-row is-selected"
            (false, false) => "entry-row"
          }
          (name, li(id~, class=row_class, menu))
        })
      },
      by=row => row.entry.name,
    )
  rows.view(rows => {
    let children : Map[String, Html] = Map::from_iter(rows.iter())
    ul(class="plist", children)
  })
}

///|
fn entry_context_menu(
  item : EntryRow,
  key : EntryRef,
  emit : Emit[Msg],
  appearance : EntryAppearance,
  openers : @tuzi.OpenRegistry?,
) -> Val[Html] {
  let { entry, row, selected, .. } = item
  let entry_color = @presentation.entry_color(entry, appearance)
  let send = emit.map(event => EntryEvent(key, event))
  let row_attrs = @html.Attrs::build().on_click(_ => send(Click))
  let children = [
    span(class="entry-meta entry-index", "\{row + 1}"),
    div(
      class="entry-open-area",
      attrs=@html.Attrs::build().on_dblclick(_ => send(Open)),
      [
        div(
          class="entry-name-cell",
          [
            ..if selected {
              [
                span(
                  class="entry-select-mark",
                  attrs=@html.Attrs::build().aria_hidden("true"),
                  "+",
                ),
              ]
            } else {
              []
            },
            entry.name_view(entry_color),
          ],
        ),
        entry_size_view(entry),
        entry_time_view(entry),
      ],
    ),
  ]
  @rui.context_menu(id=key.menu_id(), scope => {
    fragment([
      @rui.context_menu_trigger(
        scope,
        tabindex=-1,
        class="entry-trigger",
        attrs=row_attrs,
        children,
      ),
      entry_menu_content(
        scope,
        {
          pane: key.pane,
          path: item.directory.join(Path("./\{entry.name}")),
          entry,
        },
        openers,
        send.map(action => Menu(action)),
        transfer_disabled=item.transfer_disabled,
      ),
    ])
  })
}
