import AppKit

let options = Array(CommandLine.arguments.dropFirst())

if options.contains("--print-readings") {
    await Diagnostics.printReadings()
    exit(0)
}

let application = NSApplication.shared
let delegate = AppDelegate(picture: Diagnostics.pictureRequest(from: options))
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
