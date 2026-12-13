import AppKit
let arguments=CommandLine.arguments
if arguments.contains("--check") { try checks() } else if arguments.contains("--movie") || arguments.contains("--preview") {
    try demo(arguments.contains("--movie"))
} else if arguments.contains("--activity") {
    print("active",Activity().poll())
} else {
    let app=NSApplication.shared
    let delegate=Companion()
    app.setActivationPolicy(.accessory)
    app.delegate=delegate
    app.run()
}
