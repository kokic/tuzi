///|
async fn serve_file(req : @moonback.Request, res : @moonback.Responder) -> Unit {
  guard required_path_query(req, res, label="File") is Some(path) else {
    return
  }
  stream_file(path, res)
}

///|
/// Reads the non-empty `path` query parameter, answering 400 when it is missing.
async fn required_path_query(
  req : @moonback.Request,
  res : @moonback.Responder,
  label~ : String,
) -> Path? {
  guard req.query().get("path") is Some(path) && !path.is_empty() else {
    res.send_text("\{label} path is required", status=400)
    return None
  }
  Some(Path(path))
}

///|
async fn stream_file(path : Path, res : @moonback.Responder) -> Unit {
  let file = try {
    guard @async_fs.kind(path.to_native()) is Regular else {
      res.send_text("Not a regular file", status=415)
      return
    }
    @async_fs.open(path.to_native(), mode=ReadOnly)
  } catch {
    error => {
      let failure = api_failure(error)
      let status = match failure.code {
        NotFound => 404
        PermissionDenied => 403
        _ => 500
      }
      res.send_text(failure.message, status~)
      return
    }
  }
  defer file.close()
  let size = file.size()
  guard @shared.preview_content_type(path, size) is Some(content_type) else {
    res.send_text(
      "Unsupported file format: unknown files must be at most 1 MiB",
      status=415,
    )
    return
  }
  let headers : Array[(String, String)] = [
    ("Content-Type", content_type),
    ("Content-Length", size.to_string()),
    ("Cache-Control", "no-store"),
    ("X-Content-Type-Options", "nosniff"),
    ..if content_type.has_prefix("text/html") ||
      content_type == "image/svg+xml" ||
      content_type.has_prefix("application/xml") {
      [
        (
          "Content-Security-Policy", "sandbox allow-downloads; default-src 'none'; style-src 'unsafe-inline'",
        ),
      ]
    },
    ..if path.basename().to_lower().has_suffix(".svgz") {
      [("Content-Encoding", "gzip")]
    },
  ]
  let writer = res.respond(headers~)
  let buffer = FixedArray::make(64 * 1024, b'\x00')
  while true {
    let count = file.read_into(buffer.mut_view())
    guard count > 0 else { break }
    writer.write(Bytes::from_array(buffer[:count]))
  }
}

///|
async fn serve_image(
  req : @moonback.Request,
  res : @moonback.Responder,
) -> Unit {
  guard required_path_query(req, res, label="Image") is Some(path) else {
    return
  }
  let name = path.basename()
  guard @shared.image_content_type(name) is Some(_) else {
    res.send_text("Unsupported image format", status=415)
    return
  }
  stream_file(path, res)
}
