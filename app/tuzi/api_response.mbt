///|
priv suberror RequestError {
  InvalidRequest(String)
}

///|
fn[T : @json.FromJson] decode_json(value : Json) -> T raise RequestError {
  @json.from_json(value) catch {
    error => raise InvalidRequest(error.to_string())
  }
}

///|
async fn[T : @json.FromJson] decode_request(req : @moonback.Request) -> T {
  let text = req.body.text()
  let value = @json.parse(text) catch {
    error => raise InvalidRequest(error.to_string())
  }
  decode_json(value)
}

///|
async fn[T : ToJson] respond(
  res : @moonback.Responder,
  action : async () -> T,
) -> Unit {
  let response : @shared.ApiResponse[T] = Success(action()) catch {
    error => Failure(api_failure(error))
  }
  res.send_json(ToJson::to_json(response))
}

///|
fn api_failure(error : Error) -> @shared.ApiFailure {
  let (code, message) : (@shared.ApiErrorCode, String) = match error {
    InvalidRequest(message) => (InvalidRequest, message)
    MarkdownChanged =>
      (Conflict, "The file changed on disk since it was opened")
    MarkdownTargetNotRegular =>
      (Unsupported, "Only regular Markdown files can be saved")
    @opener.OpenError::UnknownOpener(_)
    | @opener.OpenError::DefaultNotListed(_) as error =>
      (InvalidRequest, Show::to_string(error))
    @opener.OpenError::NotApplicable(_)
    | @opener.OpenError::UnsupportedTarget(_) as error =>
      (Unsupported, Show::to_string(error))
    @opener.OpenError::ProgramMissing(_) as error =>
      (NotFound, Show::to_string(error))
    @fsops.FileError::InvalidName(_) as error =>
      (InvalidName, Show::to_string(error))
    @archive.ArchiveError::InvalidName(_) as error =>
      (InvalidName, Show::to_string(error))
    @fsops.FileError::InvalidTarget(_) as error =>
      (InvalidTarget, Show::to_string(error))
    @archive.OutputIsInput(_) as error =>
      (InvalidTarget, Show::to_string(error))
    @fsops.FileError::UnsupportedEntry(_) as error =>
      (Unsupported, Show::to_string(error))
    @archive.ArchiveError::UnsupportedEntry(_) as error =>
      (Unsupported, Show::to_string(error))
    @fsops.CleanupFailed(_, _) | @fsops.SourceRemovalFailed(_, _, _) as error =>
      (PartialFailure, Show::to_string(error))
    @fsops.LinkError::AbsolutePathRequired(_) as error =>
      (InvalidTarget, Show::to_string(error))
    @fsops.LinkError::RecoveryFailed(_, _) as error =>
      (PartialFailure, Show::to_string(error))
    @fsops.LinkError::LinkCommandFailed(_, _, _) as error =>
      (Io, Show::to_string(error))
    @archive.EmptySelection | @archive.InvalidCompressionLevel(_) as error =>
      (InvalidRequest, Show::to_string(error))
    @archive.ExtractionError::UnsafePath(_) as error =>
      (InvalidName, Show::to_string(error))
    @zip.ZipError(UnsupportedCompression(_) | UnsupportedFeature, message) =>
      (Unsupported, message)
    @zip.ZipError(_, message) => (InvalidRequest, message)
    @git.GitBusy =>
      (Busy, "A Git operation is already running for this repository")
    @git.GitMissing as error => (GitUnavailable, Show::to_string(error))
    @git.OperationBlocked(reason) => (InvalidRequest, reason)
    @git.InvalidGitPath(_)
    | @git.InvalidLocalReference(_)
    | @git.InvalidSwitchReference(_) as error =>
      (InvalidRequest, Show::to_string(error))
    @git.WorktreeNotFound(_) as error => (NotFound, Show::to_string(error))
    @git.BranchChanged | @git.WorktreeInUse(_) as error =>
      (Conflict, Show::to_string(error))
    @git.CommandFailed(..) as error => (GitFailed, Show::to_string(error))
    @async_io.ReaderError::TransportError(cause, ..)
    | @async_io.WriterError::TransportError(cause, ..) =>
      return api_failure(cause)
    @fsops.FileError::DestinationExists(_) as error =>
      (Conflict, Show::to_string(error))
    @os_error.OsError(AlreadyExists, ..) as error =>
      (Conflict, error.to_string())
    @os_error.OsError(AccessDenied, ..) as error =>
      (PermissionDenied, error.to_string())
    @os_error.OsError(NotFound, ..) as error => (NotFound, error.to_string())
    _ => (Io, error.to_string())
  }
  { code, message, }
}
