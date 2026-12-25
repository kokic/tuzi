///|
fn Model::update(
  model : Model,
  msg : Msg,
  emit : Emit[Msg],
  toast_send : Ref[ToastSender?],
) -> (Model, Cmd) {
  let (updated, command) = model.update_message(msg, emit, toast_send)
  let (updated, listings) = updated.load_pending_panes(emit)
  let location_changed = updated.active != model.active ||
    updated.panes.0.current.path != model.panes.0.current.path ||
    updated.panes.1.current.path != model.panes.1.current.path
  let location = if updated.startup is Started && location_changed {
    updated.save_browser_location()
  } else {
    @rabbita.none
  }
  let replaced = updated.dialog_id != model.dialog_id
  let close = if model.dialog != Nil && (replaced || updated.dialog == Nil) {
    close_native_dialog()
  } else {
    @rabbita.none
  }
  let show = if replaced && updated.dialog != Nil {
    show_dialog()
  } else if updated.dialog is (Info(_, _) | FileForm(_)) &&
    (model.jobs.pending is EditorProgress(_, _)) !=
    (updated.jobs.pending is EditorProgress(_, _)) {
    focus_dialog_page()
  } else {
    @rabbita.none
  }
  (updated, @rabbita.batch([close, command, listings, location, show]))
}

///|
fn Model::update_message(
  model : Model,
  msg : Msg,
  emit : Emit[Msg],
  toast_send : Ref[ToastSender?],
) -> (Model, Cmd) {
  match msg {
    BaseFailed(error) =>
      ({ ..model, startup: StartupFailed(error), }, @rabbita.none)
    BaseRetry => ({ ..model, startup: Starting, }, request_startup(emit))
    BaseLoaded(config) => model.apply_server_config(config)
    PaneEvent(msg) => model.update_panes(msg, emit)
    SyncPanePath => model.sync_other_pane_path()
    BookmarkEvent(msg) => model.update_bookmarks(msg, emit)
    GotoOpen(pane, directory) =>
      (model.open_dialog(Goto(pane, directory)), @rabbita.none)
    GotoLoaded(pane, path, entries) =>
      model.apply_goto(pane, path, entries, emit)
    Key(kb) => model.handle_keyboard_event(kb, emit)
    SortCycle(idx) => (model.cycle_sort_order(idx), @rabbita.none)
    SortChanged(idx, sort) => (model.with_sort_order(idx, sort), @rabbita.none)
    ThemeToggle => model.toggle_theme()
    FilterOpen => (model.open_dialog(Filter), @rabbita.none)
    LocateEntry(side, name) => {
      let pane = model.pane_at(side)
      guard pane.entries.any(entry => entry.name == name) else {
        return (model, @rabbita.none)
      }
      let updated = {
        ..model.close_dialog(),
        active: side,
        panes: set_pane(model.panes, side, { ..pane, cursor: Some(name), }),
      }
      (updated, updated.scroll_to_cursor())
    }
    FileActionEvent(action) =>
      model.execute_file_action(action, model.file_action_context(), emit)
    BreadcrumbAction(target, action) => {
      let model = { ..model, active: target.pane, }
      model.execute_file_action(
        action,
        {
          items: [target],
          cursor: Some(target),
          directory: target.path,
          selection: None,
        },
        emit,
      )
    }
    OpenWith(target, id) => model.execute_opener(target, id, emit)
    EntryAction(idx, view_id, name, action) =>
      model.execute_entry_action(idx, view_id, name, action, emit)
    FromDialog(id, message) => {
      guard model.dialog != Nil && model.dialog_id == id else {
        return (model, @rabbita.none)
      }
      model.update_message(message, emit, toast_send)
    }
    FollowLink(target, fragment) => model.open_default(target, emit, fragment?)
    ShowInfo(path, entry) =>
      (model.open_dialog(Info(path, entry)), @rabbita.none)
    Submit(submission) => model.submit_tasks(submission, emit)
    TaskEvent(msg) => model.update_tasks(msg, emit)
    ActivityOpen => (model.open_dialog(Activity), @rabbita.none)
    HelpOpen => (model.open_dialog(Help), @rabbita.none)
    DialogCancel => (model.close_dialog(), @rabbita.none)
    Toast(title, description, variant) =>
      (
        model,
        toast_send.val.map_or(@rabbita.none, send => {
          send(title, description, variant)
        }),
      )
  }
}
