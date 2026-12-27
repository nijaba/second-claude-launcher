/// Where the app may run. macOS can run one opened from a disk image or Downloads from a temporary place, and the
/// command that deletes a copy's data would then name a path that soon disappears.
public enum Place {
  public static func isFine(app: String, home: String) -> Bool {
    app.hasPrefix("/Applications/") || app.hasPrefix(home + "/Applications/")
  }
}
