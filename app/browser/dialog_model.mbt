///|
priv enum NewEntryKind {
  File
  Folder
}

///|
#derive(Eq)
priv enum Dialog {
  Nil
  Help
  Activity
  Bookmarks(PaneSide)
  BookmarkDeleteConfirm(side~ : PaneSide, path~ : Path)
  Goto(GotoContext)
  TaskDetails(Int32)
  Info(InfoContext)
  Markdown(MarkdownContext)
  TextPreview(TextPreviewContext)
  SessionPreview(SessionPreviewContext)
  GitInfo(GitContext)
  DeleteConfirm(directory~ : Path, names~ : Array[String])
  RenameInput(directory~ : Path, original~ : String, input~ : String)
  ZipInput(
    directory~ : Path,
    names~ : Array[String],
    input~ : String,
    level~ : Int32,
  )
  UnzipInput(source~ : Path, input~ : String)
  NewEntryInput(directory~ : Path, input~ : String)
  GitRenameInput(context~ : GitContext, reference~ : String, input~ : String)
  GitConfirm(
    context~ : GitContext,
    operation~ : GitOperation,
    action~ : String,
    target~ : String,
    description~ : String,
  )
  Progress(ProgressBatch)
}
