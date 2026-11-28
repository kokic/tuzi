///|
fn routes(
  config : @shared.ServerConfig,
  log : Bool,
  tasks : TaskService,
  group : @async.TaskGroup[Unit],
  openers : @opener.OpenService,
) -> @moonback.Module {
  ctx => {
    ctx
    ..get("/api/base", (_req, res) => respond(res, () => config))
    ..get("/api/drives", (_req, res) => respond(res, () => @fsops.list_drives()))
    ..get("/api/image", serve_image)
    ..get("/api/file/:name", serve_file)
    ..post("/api/markdown/save", save_markdown)
    ..post("/api/open", (req, res) => {
      respond(res, () => {
        let request : @shared.OpenRequest = decode_request(req)
        openers.open(request, write_launch_log=message => {
          write_operation_log(log, message)
        })
      })
    })
    ..post("/api/list", (req, res) => {
      respond(res, () => {
        let request : @shared.ListingRequest = decode_request(req)
        write_operation_log(log, "list: \{request.path}")
        list_entries(request.path, include_markers=request.include_markers)
      })
    })
    ..post("/api/directory-counts", (req, res) => {
      respond(res, () => {
        let request : @shared.DirectoryCountsRequest = decode_request(req)
        directory_child_counts(request)
      })
    })
    ..post("/api/entry", (req, res) => {
      respond(res, () => {
        let request : @shared.DirectoryRequest = decode_request(req)
        read_entry(request.path, include_markers=false)
      })
    })
    ..post("/api/link", (req, res) => {
      respond(res, () => {
        let request : @shared.DirectoryRequest = decode_request(req)
        @fsops.read_link_target(request.path)
      })
    })
    ..get("/api/tasks", (_req, res) => respond(res, () => tasks.snapshot()))
    ..get("/api/tasks/events", (req, res) => task_events(req, res, tasks))
    ..post("/api/tasks", (req, res) => {
      respond(res, () => {
        let entries : Array[Json] = decode_request(req)
        let requests = entries.map(entry => {
          Ok(decode_json(entry)) catch {
            error => Err(api_failure(error))
          }
        })
        @shared.TaskSubmission::{
          session: tasks.session,
          results: tasks.submit(requests, group, log),
        }
      })
    })
    .post("/api/git/info", (req, res) => {
      respond(res, () => {
        let request : @shared.DirectoryRequest = decode_request(req)
        @git.read_git_info(request.path)
      })
    })
  }
}

///|
let log_mutex : @async.Mutex = Mutex()

///|
async fn write_operation_log(enabled : Bool, message : String) -> Unit {
  guard enabled else { return }
  log_mutex.acquire()
  defer log_mutex.release()
  @stdio.stdout.write("[tuzi] \{message}\n")
}
