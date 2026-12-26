// What the link router and router.sh ask macOS. It is never given a link.
// osascript -l JavaScript router.js get               prints the bundle ID of the app that has claude://
//                                   set <bundle ID>   gives claude:// to that app
//                                   front <pid>...    prints the one whose window is most in front, or nothing
ObjC.import("AppKit")
ObjC.import("CoreGraphics")
ObjC.import("CoreServices")

function run(argv) {
  const [command, ...rest] = argv
  if (command === "get") {
    const app = $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("claude://x"))
    if (app.isNil()) return ""
    const bundle = $.NSBundle.bundleWithURL(app)
    return bundle.isNil() || bundle.bundleIdentifier.isNil() ? "" : ObjC.unwrap(bundle.bundleIdentifier)
  }
  if (command === "set") {
    const status = $.LSSetDefaultHandlerForURLScheme($("claude"), $(rest[0]))
    if (status !== 0) throw new Error("macOS refused, code " + status)
    return ""
  }
  if (command === "front") {
    const pids = rest.map(Number)
    // 1 | 16: windows on screen, without the desktop; front first
    const windows = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo(1 | 16, 0)))
    const top = windows.find(w => w.kCGWindowLayer === 0 && pids.includes(w.kCGWindowOwnerPID))
    return top ? String(top.kCGWindowOwnerPID) : ""
  }
  throw new Error("Unknown command")
}
