///|
#derive(Eq)
priv enum StartupState {
  Starting
  Started
  StartupFailed(String)
}

///|
#derive(Eq)
priv struct Model {
  startup : StartupState
  theme : Theme
  entry_appearance : EntryAppearance
  openers : @tuzi.OpenRegistry?
  supports_drive_selection : Bool
  panes : (PaneStack, PaneStack)
  active : PaneSide
  bookmarks : Array[Path]
  filters : (String, String)
  editing : Bool
  dialog : Dialog
  dialog_id : Int32
  jobs : TaskState
}

///|
priv enum Msg {
  BaseLoaded(@tuzi.ServerConfig)
  BaseFailed(String)
  BaseRetry
  PaneEvent(PaneMsg)
  SyncPanePath
  BookmarkEvent(BookmarkMsg)
  GotoOpen(PaneSide, Path)
  GotoLoaded(PaneSide, Path, Array[Entry])
  Key(@dom.KeyboardEvent)
  SortCycle(PaneSide)
  SortChanged(PaneSide, SortMode)
  ThemeToggle
  HelpOpen
  FileActionEvent(FileAction)
  OpenWith(OpenTarget, String)
  EntryAction(PaneSide, Int32, String, FileAction)
  BreadcrumbAction(OpenTarget, FileAction)
  FromDialog(Int32, Msg)
  FollowLink(OpenTarget, String?)
  ShowInfo(Path, Entry)
  SubmitFiles(Array[FileOperation], Emit[String]?)
  SubmitGit(Path, GitOperation, Emit[Result[Unit, String]])
  TaskEvent(TaskMsg)
  ActivityOpen
  FilterFocus(PaneSide, Bool)
  FilterChanged(PaneSide, String)
  DialogCancel
  Toast(String, String?, @rui.ToastVariant)
}

///|
fn Model::initialize() -> Model {
  {
    startup: Starting,
    theme: Theme::default(),
    entry_appearance: EntryAppearance::default(),
    openers: None,
    supports_drive_selection: false,
    panes: (PaneStack::initialize(Path("")), PaneStack::initialize(Path(""))),
    active: Left,
    bookmarks: load_bookmarks() catch {
      _ => []
    },
    filters: ("", ""),
    editing: false,
    dialog: Nil,
    dialog_id: 0,
    jobs: TaskState::initialize(),
  }
}

///|
fn Model::toggle_theme(model : Model) -> (Model, Cmd) {
  let theme : Theme = match model.theme {
    Light => Dark
    Dark => Light
  }
  ({ ..model, theme, }, save_browser_theme(theme))
}
