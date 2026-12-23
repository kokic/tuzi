///|
#derive(Eq)
priv enum MarkdownView {
  Preview
  Code
}

///|
#derive(Eq)
priv enum MarkdownContent {
  Loading
  Failed(String)
  Loaded(MarkdownDocument)
}

///|
#derive(Eq)
priv enum MarkdownEdit {
  Clean
  Draft(String, String?)
  Saving(String)
}

///|
#derive(Eq)
priv struct MarkdownDocument {
  original : String
  normalized : String
  edit : MarkdownEdit
}

///|
fn MarkdownDocument::from_source(original : String) -> MarkdownDocument {
  // Conflict detection needs the exact source; textarea values always use LF.
  let normalized = original
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
  { original, normalized, edit: Clean, }
}

///|
priv struct MarkdownContext {
  root_id : String
  path : Path
  pane : PaneSide
  emit : Emit[Msg]
}

///|
#derive(Eq)
priv struct MarkdownState {
  view : MarkdownView
  content : MarkdownContent
  anchor_id : String?
  link_request : Int32
}

///|
priv enum MarkdownMsg {
  Loaded(Result[String, String])
  ViewChanged(MarkdownView)
  DraftChanged(String)
  Cancel
  Discard
  Save
  Saved(String, Result[Unit, RequestFailure])
  LinkClicked(MarkdownLink)
  LinkLoaded(Int32, MarkdownLink, Result[Entry, RequestFailure])
}

///|
fn markdown_dialog(
  id : Int32,
  path : Path,
  pane : PaneSide,
  fragment : String?,
  emit : Emit[Msg],
) -> Val[Html] {
  let root_id = "markdown-document-\{id}"
  let context : MarkdownContext = { root_id, path, pane, emit, }
  let (state, send) = @rabbita.create_state_with_init(
    init=(send : Emit[MarkdownMsg]) => {
      let anchor_id = markdown_anchor_id(fragment)
      (
        { view: Preview, content: Loading, anchor_id, link_request: 0, },
        @rabbita.perform(result => send(Loaded(result)), () => {
          fetch_file_text(path)
        }),
      )
    },
    update=(state, msg, send) => context.update(state, msg, send),
  )
  state
  .map(state => (state.view, state.content))
  .view(pair => context.dialog(pair.0, pair.1, send))
}

///|
fn MarkdownContext::update(
  context : MarkdownContext,
  state : MarkdownState,
  msg : MarkdownMsg,
  send : Emit[MarkdownMsg],
) -> (MarkdownState, Cmd) {
  let emit = context.emit
  match msg {
    Loaded(result) => {
      let content : MarkdownContent = match result {
        Ok(text) => Loaded(MarkdownDocument::from_source(text))
        Err(error) => Failed(error)
      }
      let state = { ..state, content, }
      (state, context.scroll_to_anchor(state))
    }
    Cancel | Discard => {
      // Keyboard and form events can arrive before the next render updates
      // the close controls. Decide against the current draft, not the DOM.
      let close = match state.content {
        Loaded({ edit: Saving(_), .. }) => false
        Loaded({ edit: Draft(_, _), .. }) => msg is Discard
        _ => true
      }
      (state, if close { emit(DialogCancel) } else { @rabbita.none })
    }
    ViewChanged(view) => {
      let state = { ..state, view, }
      (state, context.scroll_to_anchor(state))
    }
    DraftChanged(text) => {
      guard state.content is Loaded(document) && !(document.edit is Saving(_)) else {
        return (state, @rabbita.none)
      }
      let edit = if text == document.normalized {
        Clean
      } else {
        Draft(text, None)
      }
      (
        {
          ..state,
          content: Loaded({ ..document, edit, }),
          link_request: state.link_request + 1,
        },
        @rabbita.none,
      )
    }
    Save => {
      guard state.content is Loaded(document) &&
        document.edit is Draft(draft, _) else {
        return (state, @rabbita.none)
      }
      let source = if document.original.contains("\r\n") {
        draft.replace_all(old="\n", new="\r\n")
      } else {
        draft
      }
      let request : @tuzi.MarkdownSaveRequest = {
        path: context.path,
        original: document.original,
        source,
      }
      (
        { ..state, content: Loaded({ ..document, edit: Saving(draft), }), },
        request_api("/api/markdown/save", body=ToJson::to_json(request), result => {
          send(Saved(source, result))
        }),
      )
    }
    Saved(source, result) => {
      guard state.content is Loaded(document) && document.edit is Saving(draft) else {
        return (state, @rabbita.none)
      }
      match result {
        Ok(_) =>
          (
            { ..state, content: Loaded(MarkdownDocument::from_source(source)), },
            emit(Toast("Markdown saved", None, @rui.ToastDefault)),
          )
        Err(error) => {
          let message = match error {
            Rejected(_) => error.message()
            Unconfirmed(_) => "Save could not be confirmed: " + error.message()
          }
          let edit = Draft(draft, Some(message))
          ({ ..state, content: Loaded({ ..document, edit, }), }, @rabbita.none)
        }
      }
    }
    LinkClicked(link) => {
      let request = state.link_request + 1
      let state = { ..state, link_request: request, }
      if link.path == context.path && link.fragment is Some(_) {
        let state = { ..state, anchor_id: markdown_anchor_id(link.fragment), }
        return (state, context.scroll_to_anchor(state))
      }
      guard state.content is Loaded({ edit: Clean, .. }) else {
        let message = "Save or discard your changes before opening another file"
        return (state, emit(Toast(message, None, @rui.ToastDefault)))
      }
      (
        state,
        request_api(
          "/api/entry",
          body=ToJson::to_json(@tuzi.DirectoryRequest::{ path: link.path, }),
          result => send(LinkLoaded(request, link, result)),
        ),
      )
    }
    LinkLoaded(request, link, result) => {
      guard request == state.link_request else { return (state, @rabbita.none) }
      let message : Msg = match result {
        Err(error) =>
          Toast(
            "Cannot open link",
            Some(error.message()),
            @rui.ToastDestructive,
          )
        Ok(entry) =>
          FollowLink(
            { pane: context.pane, path: link.path, entry, },
            link.fragment,
          )
      }
      (state, emit(message))
    }
  }
}
