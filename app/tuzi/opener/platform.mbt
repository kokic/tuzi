///|
pub async fn open_url(url : String) -> Unit {
  system_open_command(Url).launch(url)
}

///|
priv enum SystemOpenKind {
  Url
  File
  Directory
}

///|
fn system_open_command(kind : SystemOpenKind) -> OpenCommand {
  match @async.platform {
    Windows =>
      match kind {
        Url =>
          {
            program: "cmd",
            arguments: [Literal("/c"), Literal("start"), Literal(""), Target],
          }
        File | Directory => { program: "explorer.exe", arguments: [Target], }
      }
    MacOS =>
      {
        program: match kind {
          Url => "open"
          File | Directory => "/usr/bin/open"
        },
        arguments: [Target],
      }
    Linux => { program: "xdg-open", arguments: [Target], }
    @async_types.Platform::.. => panic()
  }
}
