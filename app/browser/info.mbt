///|
priv struct InfoContext {
  path : Path
  entry : Entry
}

///|
fn information_dialog(
  id : Int32,
  path : Path,
  entry : Entry,
  jobs : Val[TaskState],
  emit : Emit[Msg],
) -> Val[Html] {
  let context : InfoContext = { path, entry, }
  let preview = if entry.kind is Ok(kind) && !kind.is_dir() {
    if @tuzi.font_content_type(entry.name) is Some(_) {
      font_preview(id, path)
    } else if @tuzi.image_content_type(entry.name) is Some(_) {
      Val::constant(context.image_view())
    } else {
      Val::constant(@html.nothing)
    }
  } else {
    Val::constant(@html.nothing)
  }
  let git = entry.name == ".git"
  fn information(panel : Val[Array[Html]]) -> Val[Html] {
    if entry.is_link() {
      context.link_dialog(
        preview,
        panel,
        jobs.map(jobs => jobs.submitting()),
        emit,
        tall=git,
      )
    } else {
      let fields = context.fields_view(emit, [])
      preview.view2(panel, (preview, content) => {
        information_view([preview, ..fields, ..content], emit, tall=git)
      })
    }
  }
  if git {
    git_dialog(path, jobs, emit, information)
  } else {
    information(Val::constant([]))
  }
}
