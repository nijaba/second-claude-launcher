// Asks the Claude with a given process ID to show its window, as a click in the Dock does, and brings it forward.
// The process ID matters: every copy is the same app to macOS. launcher.zsh has the same code, as it must stand alone.
// osascript -l JavaScript forward.js <process ID>
ObjC.import("AppKit")

function run(argv) {
  const pid = Number(argv[0]), D = $.NSAppleEventDescriptor, error = Ref()
  const event = D.appleEventWithEventClassEventIDTargetDescriptorReturnIDTransactionID(
    0x61657674, 0x72617070, D.descriptorWithProcessIdentifier(pid), -1, 0)    // aevt, rapp: reopen
  event.sendEventWithOptionsTimeoutError(1, 3, error)    // 1: no reply wanted
  if (error[0] && !error[0].isNil()) throw new Error(ObjC.unwrap(error[0].localizedDescription))
  $.NSRunningApplication.runningApplicationWithProcessIdentifier(pid).activateWithOptions(3)
}
