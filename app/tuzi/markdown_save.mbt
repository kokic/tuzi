///|
priv suberror MarkdownSaveError {
  MarkdownChanged
  MarkdownTargetNotRegular
}

///|
let markdown_save_mutex : @async.Mutex = Mutex()

///|
async fn save_markdown(
  req : @moonback.Request,
  res : @moonback.Responder,
) -> Unit {
  respond(res, () => {
    guard req.headers
      .get("Content-Type")
      .map_or(false, value => {
        value.split_once(";").map_or(value, pair => pair.0).trim() ==
        "application/json"
      }) else {
      raise InvalidRequest("Expected an application/json request")
    }
    let request : @shared.MarkdownSaveRequest = decode_request(req)
    save_markdown_file(request)
  })
}

///|
async fn save_markdown_file(request : @shared.MarkdownSaveRequest) -> Unit {
  let path = request.path
  let name = path.basename().to_lower()
  guard name.has_suffix(".md") || name.has_suffix(".markdown") else {
    raise InvalidRequest("Only .md and .markdown files can be saved")
  }
  let native = path.to_native()
  let expected = @utf8.encode(request.original)
  markdown_save_mutex.acquire()
  defer markdown_save_mutex.release()
  guard @async_fs.kind(native, follow_symlink=false) is Regular else {
    raise MarkdownTargetNotRegular
  }
  let revision = {
    let current = @async_fs.open(native, mode=ReadOnly)
    defer current.close()
    guard current.kind() is Regular else { raise MarkdownTargetNotRegular }
    let revision = current.ctime()
    guard current.size() == expected.length().to_int64() &&
      current.read_all().binary() == expected else {
      raise MarkdownChanged
    }
    revision
  }
  guard @async_fs.ctime(native, follow_symlink=false) == revision else {
    raise MarkdownChanged
  }
  @async.protect_from_cancel(() => {
    @async_fs.write_file(native, request.source, create_mode=TruncateExisting)
  })
}
