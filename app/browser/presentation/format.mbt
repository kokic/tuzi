///|
pub(all) struct FormattedFileSize {
  value : String
  unit : String
}

///|
pub impl Show for FormattedFileSize with fn output(self, logger) {
  logger.write_string(self.value)
  logger.write_string(self.unit)
}

///|
pub extend FormattedFileSize with Show::{to_string, output}

///|
pub fn format_file_size(size : Int64) -> FormattedFileSize {
  let units = ["B", "K", "M", "G", "T"]
  let (scale, i) = for scale = 1L, i = 0 {
    let can_scale_up = size >= scale * 1024L && i + 1 < units.length()
    guard can_scale_up else { break (scale, i) }
    continue scale * 1024L, i + 1
  }
  let whole = size / scale
  let frac = size % scale * 10L / scale
  let value = if frac == 0L { "\{whole}" } else { "\{whole}.\{frac}" }
  { value, unit: units[i], }
}

///|
pub(all) struct FormattedTimestamp {
  year : String
  month_day : String
  clock : String
}

///|
pub impl Show for FormattedTimestamp with fn output(self, logger) {
  logger.write_string(self.year)
  logger.write_string("-")
  logger.write_string(self.month_day)
  logger.write_string(" ")
  logger.write_string(self.clock)
}

///|
pub extend FormattedTimestamp with Show::{to_string, output}

///|
pub fn format_timestamp(
  sec : Int64,
  seconds~ : Bool = false,
) -> FormattedTimestamp {
  let parts = local_timestamp_parts(sec.to_double(), seconds)
  { year: parts[0], month_day: parts[1], clock: parts[2], }
}

///|
extern "js" fn local_timestamp_parts(
  sec : Double,
  seconds : Bool,
) -> FixedArray[String] =
  #| (sec, seconds) => {
  #|   const date = new Date(sec * 1000);
  #|   const pad = n => String(n).padStart(2, '0');
  #|   const monthDay = pad(date.getMonth() + 1) + '-' + pad(date.getDate());
  #|   const clock = pad(date.getHours()) + ':' + pad(date.getMinutes());
  #|   return [String(date.getFullYear()), monthDay,
  #|           seconds ? clock + ':' + pad(date.getSeconds()) : clock];
  #| }
