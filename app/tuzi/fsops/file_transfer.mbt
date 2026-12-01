///|
pub async fn copy_entry(from : Path, to : Path) -> Unit {
  validate_transfer(from, to)
  copy_tree(from, to)
}

///|
async fn copy_tree(from : Path, to : Path) -> Unit {
  let kind = @async_fs.kind(from.to_native(), follow_symlink=false)
  match kind {
    Directory => {
      @async_fs.mkdir(to.to_native())
      errdefer cleanup_copy(to)
      let dir = @async_fs.opendir(from.to_native())
      defer dir.close()
      while dir.next(include_hidden=true, include_special=false) is Some(entry) {
        let child = Path("./\{entry.name}")
        copy_tree(from.join(child), to.join(child))
      }
    }
    Regular => copy_file(from, to)
    _ => raise FileError::UnsupportedEntry(from.to_string())
  }
}

///|
pub async fn cleanup_copy(path : Path) -> Unit nocancel {
  @async.protect_from_cancel(() => {
    remove_path(path) catch {
      error => raise CleanupFailed(path, error)
    }
  })
}

///|
async fn copy_file(from : Path, to : Path) -> Unit {
  let src = @async_fs.open(from.to_native(), mode=ReadOnly)
  defer src.close()
  let dst = @async_fs.create(to.to_native(), allow_existing=false)
  defer dst.close()
  errdefer {
    dst.close()
    cleanup_copy(to)
  }
  let buffer = FixedArray::make(64 * 1024, b'\x00')
  while true {
    let count = src.read_into(buffer.mut_view())
    guard count > 0 else { break }
    dst.write(Bytes::from_array(buffer[:count]))
    @async.pause()
  }
}

///|
extern "C" fn is_cross_device_error(code : Int32) -> Bool = "tuzi_is_cross_device_error"

///|
pub async fn move_entry(from : Path, to : Path) -> Unit {
  validate_transfer(from, to)
  rename_path(from, to) catch {
    @os_error.OsError(_, raw_code~, ..) as error => {
      guard is_cross_device_error(raw_code) else { raise error }
      copy_tree(from, to)
      remove_path(from) catch {
        error => raise SourceRemovalFailed(from, to, error)
      }
    }
    error => raise error
  }
}
