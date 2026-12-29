import AppKit

final class Launcher: NSObject, NSApplicationDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 430, height: 230),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
    let status = NSTextField(wrappingLabelWithString: "")
    let action = NSButton()
    var server: Process?
    var sender: URL?
    let testing = CommandLine.arguments.contains("--check")

    func applicationDidFinishLaunching(_ notification: Notification) {
        window.title = "FramePost"
        window.isReleasedWhenClosed = false
        let title = NSTextField(labelWithString: "Показ экрана")
        title.font = .boldSystemFont(ofSize: 24)
        status.textColor = .secondaryLabelColor
        status.alignment = .center
        status.widthAnchor.constraint(equalToConstant: 365).isActive = true
        action.bezelStyle = .rounded
        action.controlSize = .large
        action.target = self
        action.action = #selector(openSender)
        action.keyEquivalent = "\r"
        let quit = NSButton(title: "Завершить и выйти", target: NSApp, action: #selector(NSApplication.terminate(_:)))
        quit.keyEquivalent = "q"
        let stack = NSStackView(views: [title, status, action, quit])
        stack.orientation = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = window.contentView!
        content.addSubview(stack)
        stack.centerXAnchor.constraint(equalTo: content.centerXAnchor).isActive = true
        stack.centerYAnchor.constraint(equalTo: content.centerYAnchor).isActive = true
        window.center()
        if !testing {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        launch()
    }

    func launch() {
        action.isEnabled = false
        action.title = "Подключение…"
        status.stringValue = "Подключаемся к Cloudflare. Затем откроется браузер для выбора окна или экрана."
        let mac = Bundle.main.executableURL!.deletingLastPathComponent()
        let process = Process()
        process.executableURL = mac.appendingPathComponent("node")
        process.arguments = [Bundle.main.resourceURL!.appendingPathComponent("server.mjs").path,
                             "--public", "--no-open", "--desktop"]
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": NSHomeDirectory(),
                               "TMPDIR": NSTemporaryDirectory()]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { task in
            DispatchQueue.main.async {
                if self.server === task { self.failed() }
            }
        }
        server = process
        do { try process.run() } catch { failed(); return }
        DispatchQueue.global().async {
            let data = pipe.fileHandleForReading.availableData
            guard let line = String(data: data, encoding: .utf8)?.split(separator: "\n").first,
                  line.hasPrefix("Sender (private): "),
                  let url = URL(string: String(line.dropFirst("Sender (private): ".count))),
                  url.host == "127.0.0.1" else { return }
            DispatchQueue.main.async {
                guard self.server === process else { return }
                self.sender = url
                self.status.stringValue = "Выберите источник в браузере. Оставьте приложение открытым до конца показа."
                self.action.title = "Открыть в браузере"
                self.action.isEnabled = true
                if self.testing {
                    print(line)
                    fflush(stdout)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 45) { NSApp.terminate(nil) }
                } else { self.openSender() }
            }
        }
    }

    func failed() {
        server = nil
        sender = nil
        if testing { exit(1) }
        status.stringValue = "Не удалось запустить сервер или туннель Cloudflare. Проверьте сеть и доступ к Cloudflare на порту 7844."
        action.title = "Повторить"
        action.isEnabled = true
    }

    @objc func openSender() {
        guard let sender = sender else { launch(); return }
        NSWorkspace.shared.open(sender)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) {
        if let task = server, task.isRunning {
            server = nil
            task.terminate()
            task.waitUntilExit()
        }
    }
}

let app = NSApplication.shared
let launcher = Launcher()
app.delegate = launcher
app.setActivationPolicy(launcher.testing ? .accessory : .regular)
app.run()
