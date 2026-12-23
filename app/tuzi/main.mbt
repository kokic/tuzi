///|
let default_host = "127.0.0.1"

///|
let default_port : UInt16 = 4000

///|
priv suberror PortError {
  OutOfRange(UInt32)
}

///|
impl Show for PortError with fn to_string(self) {
  match self {
    OutOfRange(port) => "Port must be between 1 and 65535: \{port}"
  }
}

///|
async fn main {
  let cmd = build_command().parse()
  let host = match cmd.values {
    { "host": [host], .. } => host
    _ => default_host
  }
  let port = server_port(@env.get_env_vars(), cmd)
  let openers = @opener.OpenService::new()
  let config = parse_server_config(cmd, openers.registry)
  let headless = cmd.flags.get("headless").unwrap_or(false)
  let log = !cmd.flags.get("silent").unwrap_or(false)
  let assets = @bundle.open_self()
  defer (if assets is Some(files) { files.close() })
  let resources = static_resources(assets)
  let tasks = TaskService::new()
  @async.with_task_group(group => {
    let app = @moonback.App(
      ctx => {
        ctx.add_middleware(resources)
        routes(config, log, tasks, group, openers)(ctx)
      },
      config=@moonback.Config(stop_timeout=0),
    )
    defer app.close()
    let listener = @moonback.listen(reuse_addr=true, host~, port~)
    if !headless {
      launch_browser(listener.local_addr().to_string(), port)
    }
    app.serve(listener)
  })
}

///|
fn static_resources(
  assets : @bundle.Bundle?,
) -> @moonback.Middleware raise @path.ResolveError {
  if assets is Some(files) {
    return @static.from_reader(
      path => files.read(path),
      rewrite_trailing_slash_index=true,
    )
  }
  let root = match @env.get_env_var("WARREN_DIST") {
    Some(root) => root
    None => @path.Path(@env.args()[0]).resolve().dirname().to_string()
  }
  @static.new(root~, rewrite_trailing_slash_index=true)
}

///|
fn build_command() -> @argparse.Command {
  Command(
    "tuzi",
    about="A minimal file browser",
    flags=[
      FlagArg("headless", about="run without opening the browser"),
      FlagArg("silent", about="disable logging of file operations"),
    ],
    options=[
      OptionArg(
        "entry-appearance",
        about="entry appearance: plain or decorated (file type colors), default \{@shared.EntryAppearance::default().to_string()}",
      ),
      OptionArg("host", about="server IP address, default \{default_host}"),
      OptionArg("port", short='p', about="server port, default \{default_port}"),
      OptionArg(
        "theme",
        short='t',
        about="color theme: light or dark, default \{@shared.Theme::default().to_string()}",
      ),
    ],
    positionals=[
      PositionArg("path", about="directory to open (default: history or cwd)"),
    ],
  )
}

///|
fn server_port(
  env : Map[String, String],
  cmd : @argparse.Matches,
) -> UInt16 raise {
  let port = match () {
    _ if env.get("WARREN_PORT") is Some(port) => port
    _ if cmd.values.get("port") is Some([port]) => port
    _ => return default_port
  }
  let port = @string.parse_uint(port)
  guard port >= 1U && port <= 65535U else { raise PortError::OutOfRange(port) }
  port.to_uint16()
}

///|
fn parse_server_config(
  cmd : @argparse.Matches,
  openers : @shared.OpenRegistry,
) -> @shared.ServerConfig raise @path.ResolveError {
  let (path, startup) : (@path.Path, @shared.StartupMode) = match cmd.values {
    { "path": [path], .. } => (Path(path), OpenDirectory)
    _ => (Path("."), RestoreHistory)
  }
  let base = @fsops.path_from_native(path.resolve().to_string())
  let theme = {
    guard cmd.values.get("theme") is Some([theme]) else {
      @shared.Theme::default()
    }
    @shared.Theme::parse(theme)
  }
  let entry_appearance = {
    guard cmd.values.get("entry-appearance") is Some([appearance]) else {
      @shared.EntryAppearance::default()
    }
    @shared.EntryAppearance::parse(appearance)
  }
  {
    base,
    startup,
    theme,
    entry_appearance,
    openers,
    supports_drive_selection: @fsops.SupportsDriveSelection,
  }
}

///|
async fn launch_browser(addr : String, port : UInt16) -> Unit {
  let endpoint = if addr == "0.0.0.0:\{port}" {
    "\{default_host}:\{port}"
  } else if addr == "[::]:\{port}" {
    "[::1]:\{port}"
  } else {
    addr
  }
  let url = "http://\{endpoint}/"
  @stdio.stdout.text.write("tuzi: \{url}\n")
  @opener.open_url(url)
}
