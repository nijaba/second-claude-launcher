// What router.sh and status.sh ask macOS. It is never given a link.
// osascript -l JavaScript router.js get               prints the bundle ID of the app that has claude://
//                                   set <bundle ID>   gives claude:// to that app
ObjC.import("AppKit")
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
  throw new Error("Unknown command")
}
