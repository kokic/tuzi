///|
const FilterListId = "tuzi-filter-results"

///|
fn scroll_filter(cursor : Int32) -> Cmd {
  @cmd.custom_cmd(kind=AfterRender, _ => {
    if cursor == 0 {
      if @dom.document().get_element_by_id(FilterListId).to_option()
        is Some(list) {
        list.set_scroll_top(0.0)
      }
    } else if @dom.document()
      .get_element_by_id("\{FilterListId}-\{cursor}")
      .to_option()
      is Some(row) {
      row.scroll_into_view_with_options(block="nearest", container="nearest")
    }
  })
}

///|
fn filter_dialog(model : Val[Model], emit : Emit[Msg]) -> Val[Html] {
  let (filter, send) = @rabbita.create_state(
    FileFilter::{ side: None, query: "", cursor: 0, },
    update=FileFilter::update,
  )
  let groups = model.map2(filter.map(f => f.query), Model::filter_groups)
  filter.view3(groups, model.map(m => m.entry_appearance), (
    state,
    groups,
    appearance,
  ) => {
    let visible = groups.visible(state.side)
    let count = visible.fold(init=0, (n, group) => n + group.matches.length())
    let cursor = if state.cursor < count { state.cursor } else { 0 }
    let current = filter_target(visible, cursor)
    let mut offset = 0
    let sections = visible.map(group => {
      let options = group.matches.mapi((i, item) => {
        let index = offset + i
        let entry = item.entry
        let active = index == cursor
        div(
          id="\{FilterListId}-\{index}",
          class="filter-option",
          attrs=@html.Attrs::build()
            .role("option")
            .aria_selected(active.to_string())
            .on_mousemove(_ => {
              if active {
                @rabbita.none
              } else {
                send(Hover(index))
              }
            })
            .on_mousedown(event => {
              event.prevent_default()
              @rabbita.none
            })
            .on_click(_ => emit(EntryEvent(group.entry_ref(entry), Locate))),
          Map([
            (
              entry.name,
              entry.name_view(
                @presentation.entry_color(entry, appearance),
                highlight?=item.highlight,
              ),
            ),
          ]),
        )
      })
      offset += options.length()
      if groups is Shared(_) {
        return fragment(options)
      }
      guard !options.is_empty() else { return @html.nothing }
      let label = if group.side == Left { "Left" } else { "Right" }
      div(
        attrs=@html.Attrs::build().role("group").aria_label(label),
        [
          div(class="filter-heading", "\{label} · \{options.length()}"),
          ..options,
        ],
      )
    })
    let input = @html.Attrs::build()
      .role("combobox")
      .aria_controls(FilterListId)
      .aria_expanded("true")
      .aria_autocomplete("list")
      .on_keydown(event => {
        guard !event.is_composing() &&
          !event.ctrl_key() &&
          !event.meta_key() &&
          !event.alt_key() &&
          current is Some((group, entry)) else {
          return @rabbita.none
        }
        match event.key() {
          "ArrowDown" => {
            event.prevent_default()
            send(Move((cursor + 1) % count))
          }
          "ArrowUp" => {
            event.prevent_default()
            send(Move((cursor + count - 1) % count))
          }
          "Enter" => {
            event.prevent_default()
            if event.repeat() {
              @rabbita.none
            } else {
              emit(EntryEvent(group.entry_ref(entry), Locate))
            }
          }
          _ => @rabbita.none
        }
      })
    if current is Some(_) {
      ignore(input.aria_activedescendant("\{FilterListId}-\{cursor}"))
    }
    let body = [
      search_input(
        Controlled(
          value=state.query,
          attrs=input,
          on_input=send.map(query => Query(query)),
        ),
        label="Filter by name",
        placeholder="Filter by name…",
      ),
      div(
        id=FilterListId,
        attrs=@html.Attrs::build()
          .role("listbox")
          .aria_label("Matching files and folders"),
        if count == 0 {
          [div(class="filter-empty", "No matching files or folders.")]
        } else {
          sections
        },
      ),
      div(
        class="filter-footer",
        match current {
          Some((group, entry)) => {
            let target = group.path.join(Path("./\{entry.name}"))
            let path = if entry.is_dir() {
              "\{target}/"
            } else {
              target.to_string()
            }
            [
              span(
                class="filter-path",
                title=path,
                span(attrs=@html.Attrs::build().dir("ltr"), path),
              ),
              span("↵ Locate"),
            ]
          }
          None => [span("0 results")]
        },
      ),
    ]
    @rui.dialog(
      id=DialogId,
      class="file-filter",
      attrs=@html.Attrs::build().aria_label("Filter files"),
      on_cancel=emit(DialogCancel),
      on_close=_ => emit(DialogCancel),
      style=[
        "padding: 0", "width: min(33rem, calc(100% - 2rem))", "margin-block: min(12dvh, 6rem) auto",
        "max-height: calc(100dvh - min(12dvh, 6rem) - 1rem)",
      ],
      match groups {
        Shared(_) => fragment(body)
        Split(left, right) =>
          filter_tabs(
            left.matches.length(),
            right.matches.length(),
            state.side,
            send,
            body,
          )
      },
    )
  })
}

///|
fn filter_tabs(
  left : Int32,
  right : Int32,
  side : PaneSide?,
  send : Emit[FileFilterMsg],
  body : Array[Html],
) -> Html {
  let tabs : Array[(PaneSide?, String, Int32)] = [
    (None, "All", left + right),
    (Some(Left), "Left", left),
    (Some(Right), "Right", right),
  ]
  let selected = match side {
    None => "All"
    Some(Left) => "Left"
    Some(Right) => "Right"
  }
  @rui.tabs_root(value=selected, style=["gap: 0"], [
    @rui.tabs_list(
      variant=TabsLine,
      aria_label="Filter panes",
      style=[
        "height: auto", "padding: 5px 0 4px", "margin-inline: 0.65rem 2.5rem", "max-width: calc(100% - 3.15rem)",
      ],
      tabs.map(tab => {
        let (target, label, count) = tab
        @rui.tabs_trigger(
          value=label,
          id="filter-tab-\{label}",
          controls="filter-panel",
          selected=side == target,
          style=["flex: none"],
          attrs=@html.Attrs::build().on_mousedown(event => {
            event.prevent_default()
            focus_dialog_page(force=true)
          }),
          on_value_change=send.map(_ => Show(target)),
          [
            if side == target {
              @html.strong(label)
            } else {
              span(label)
            },
            span(class="filter-count", count.to_string()),
          ],
        )
      }),
    ),
    @rui.tabs_content(
      id="filter-panel",
      value=selected,
      selected=true,
      labelledby="filter-tab-\{selected}",
      body,
    ),
  ])
}
