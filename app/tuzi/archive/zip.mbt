///|
using @uniform_path {type Path}

///|
priv struct ZipOutput {
  file : @async_fs.File
  mut pending : Array[Bytes]
}

///|
async fn ZipOutput::flush(self : ZipOutput) -> Unit {
  let pending = self.pending
  self.pending = []
  for bytes in pending {
    self.file.write(bytes)
  }
  @async.pause()
}

///|
pub async fn zip_entries(
  path : Path,
  names : Array[String],
  name : String,
  level~ : Int32,
) -> Unit {
  let output = path.join(Path("./\{name}")).to_native()
  let file = @async_fs.create(output, allow_existing=false)
  defer file.close()
  errdefer {
    file.close()
    @async_fs.remove(output)
  }
  let sink : ZipOutput = { file, pending: [], }
  let writer = @zip.Writer(bytes => sink.pending.push(bytes.to_owned()), level~)
  for entry in names {
    add_archive_entry(writer, sink, path.join(Path("./\{entry}")), entry)
  }
  writer.finish()
  sink.flush()
}

///|
async fn add_archive_entry(
  writer : @zip.Writer,
  sink : ZipOutput,
  path : Path,
  name : String,
) -> Unit {
  let basename = path.basename()
  guard basename != ".DS_Store" && basename != "__MACOSX" else { return }
  let kind = @async_fs.kind(path.to_native(), follow_symlink=false)
  match kind {
    Directory => {
      writer.insert(name + "/", b"", compression=Store)
      sink.flush()
      let dir = @async_fs.opendir(path.to_native())
      defer dir.close()
      while dir.next(include_hidden=true, include_special=false) is Some(entry) {
        validate_archive_name(entry.name)
        add_archive_entry(
          writer,
          sink,
          path.join(Path("./\{entry.name}")),
          name + "/" + entry.name,
        )
      }
    }
    Regular => {
      let file = @async_fs.open(path.to_native(), mode=ReadOnly)
      defer file.close()
      writer.begin_entry(
        name,
        compression=archive_compression(basename),
        size=file.size().reinterpret_as_uint64(),
      )
      sink.flush()
      let buffer = FixedArray::make(64 * 1024, b'\x00')
      while true {
        let count = file.read_into(buffer.mut_view())
        guard count > 0 else { break }
        writer.write(Bytes::from_array(buffer[:count]))
        sink.flush()
      }
      writer.end_entry()
      sink.flush()
    }
    _ => raise ArchiveError::UnsupportedEntry(path.to_string())
  }
}
