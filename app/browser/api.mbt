///|
#derive(Eq)
priv enum RequestFailure {
  Rejected(@tuzi.ApiFailure)
  Unconfirmed(String)
}

///|
fn RequestFailure::message(self : RequestFailure) -> String {
  match self {
    Rejected(error) => error.message
    Unconfirmed(message) => message
  }
}

///|
fn RequestFailure::submission_message(self : RequestFailure) -> String {
  match self {
    Rejected(error) => error.message
    Unconfirmed(message) =>
      "Submission not confirmed; check Activity before trying again: " + message
  }
}

///|
fn request_directory_listing(
  targets : Array[ListingTarget],
  path : Path,
  include_markers : Bool,
  emit : Emit[Msg],
) -> Cmd {
  request_api(
    "/api/list",
    body=ToJson::to_json(@tuzi.ListingRequest::{ path, include_markers, }),
    result => emit(PaneEvent(ListLoaded(targets, path, result))),
  )
}

///|
/// Fetches the raw contents of a file through `/api/file`.
async fn fetch_file_text(path : Path) -> Result[String, String] noraise {
  try {
    let (response, data) = @http.get(@dom.window().origin() + path.file_url())
    guard response.code is (200..<300) else {
      return Err("HTTP \{response.code} \{response.reason}")
    }
    Ok(data.text())
  } catch {
    error => Err(error.to_string())
  }
}

///|
fn[T : FromJson] request_api(
  path : String,
  receive : Emit[Result[T, RequestFailure]],
  body? : Json,
) -> Cmd {
  @rabbita.perform(result => receive(result), () => {
    try {
      let url = @dom.window().origin() + path
      let (response, data) = if body is Some(body) {
        @http.post_json(url, body, headers={
          "Content-Type": "application/json",
        })
      } else {
        @http.get(url)
      }
      guard response.code is (200..<300) else {
        return Err(Unconfirmed("HTTP \{response.code} \{response.reason}"))
      }
      let response : @tuzi.ApiResponse[T] = @json.from_json(data.json())
      match response {
        Success(value) => Ok(value)
        Failure(error) => Err(Rejected(error))
      }
    } catch {
      error => Err(Unconfirmed(error.to_string()))
    }
  })
}
