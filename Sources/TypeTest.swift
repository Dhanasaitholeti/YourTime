import AppKit

/// `--type-test <file>`: opens the task panel, clicks the "New task…" box and types tasks with
/// real key events posted to the app's event queue, the same path a keyboard takes, then writes
/// what the task list holds. Catches keys that never reach the box or that do not add a task.
enum TypeTest {
    /// The Add button's frame, top-left based, reported by the button itself.
    static var addFrame: CGRect = .null
    private static var lines: [String] = []
    private static var passed = 0, failed = 0

    static func run(_ window: NSWindow, out: String) {
        let model = Model.shared
        model.select(.timer)   // Return starts the timer here, so a lost Return shows.
        if !model.showTasks { model.toggleTasks() }
        after(0.6) {
            guard let field = newTaskField(in: window) else {
                check("found the New task box", false)
                return finish(out)
            }
            click(field, in: window)
            after(0.3) {
                type("Write report\r")
                after(0.4) {
                    type("Call the bank\r")
                    after(0.4) {
                        let titles = model.tasks.book.open.map(\.title)
                        lines.append("open tasks: \(titles)")
                        check("Return adds the first task", titles.contains("Write report"))
                        check("Return adds a second task", titles.contains("Call the bank"))
                        check("the box is empty again", field.stringValue.isEmpty)
                        check("the box still has the cursor", isEditing(field, in: window))
                        check("the panel is still open", model.showTasks)
                        lostFocusTest(window, field: field, out: out)
                    }
                }
            }
        }
    }

    /// Types a title, then the box loses the cursor (as when picking a priority from its menu)
    /// before Return: the task must still be added, and the timer must not start.
    private static func lostFocusTest(_ window: NSWindow, field: NSTextField, out: String) {
        let model = Model.shared
        type("Plan the week")
        after(0.3) {
            window.makeFirstResponder(nil)
            whenKey(window, tries: 20) {
                lines.append("window is key: \(NSApp.keyWindow === window)")
                type("\r")
                after(0.4) {
                    let titles = model.tasks.book.open.map(\.title)
                    lines.append("open tasks: \(titles)")
                    check("Return after leaving the box still adds the task", titles.contains("Plan the week"))
                    check("that Return does not start a clock", !model.anyRunning)
                    click(field, in: window)
                    after(0.3) { addButtonTest(window, field: field, out: out) }
                }
            }
        }
    }

    /// Types a title, then clicks Add instead of pressing Return.
    private static func addButtonTest(_ window: NSWindow, field: NSTextField, out: String) {
        let model = Model.shared
        type("Read chapter 3")
        after(0.3) {
            guard !addFrame.isNull, let h = window.contentView?.frame.height else {
                check("found the Add button", false)
                return finish(out)
            }
            click(at: NSPoint(x: addFrame.midX, y: h - addFrame.midY), in: window)
            after(0.4) {
                let titles = model.tasks.book.open.map(\.title)
                lines.append("open tasks: \(titles)")
                check("the Add button adds a task", titles.contains("Read chapter 3"))
                check("four tasks in the list", titles.count == 4)
                finish(out)
            }
        }
    }

    // MARK: Helpers

    /// Keys reach the clock only in the key window; asks for it until it comes, up to 0.1 s × tries.
    private static func whenKey(_ window: NSWindow, tries: Int, _ f: @escaping () -> Void) {
        if NSApp.keyWindow === window || tries == 0 { return f() }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        after(0.1) { whenKey(window, tries: tries - 1, f) }
    }

    private static func check(_ name: String, _ ok: Bool) {
        lines.append("\(ok ? "PASS" : "FAIL") \(name)")
        if ok { passed += 1 } else { failed += 1 }
    }

    private static func finish(_ out: String) {
        lines.append("\(passed) passed, \(failed) failed")
        try? (lines.joined(separator: "\n") + "\n").write(toFile: out, atomically: true, encoding: .utf8)
        NSApp.terminate(nil)
    }

    private static func after(_ s: Double, _ f: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: f)
    }

    /// The panel's title box: the editable text field whose placeholder is "New task…".
    private static func newTaskField(in window: NSWindow) -> NSTextField? {
        all(NSTextField.self, in: window.contentView).first {
            $0.isEditable && ($0.placeholderString == "New task…" || $0.placeholderAttributedString?.string == "New task…")
        } ?? all(NSTextField.self, in: window.contentView).filter(\.isEditable).max { $0.frame.width < $1.frame.width }
    }

    private static func all<T: NSView>(_ type: T.Type, in root: NSView?) -> [T] {
        guard let root else { return [] }
        return root.subviews.flatMap { ($0 as? T).map { [$0] } ?? [] + all(type, in: $0) }
    }

    private static func isEditing(_ field: NSTextField, in window: NSWindow) -> Bool {
        guard let editor = window.firstResponder as? NSTextView else { return false }
        return editor.delegate as? NSTextField === field
    }

    private static func click(_ v: NSView, in window: NSWindow) {
        click(at: v.convert(NSPoint(x: v.bounds.midX, y: v.bounds.midY), to: nil), in: window)
    }

    private static func click(at p: NSPoint, in window: NSWindow) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            if let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) {
                NSApp.postEvent(e, atStart: false)
            }
        }
    }

    private static func type(_ s: String) {
        guard let window = Model.shared.window else { return }
        for ch in s {
            let str = String(ch)
            let code: UInt16 = ch == "\r" ? 36 : ch == " " ? 49 : 0
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                if let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                            windowNumber: window.windowNumber, context: nil, characters: str,
                                            charactersIgnoringModifiers: str, isARepeat: false, keyCode: code) {
                    NSApp.postEvent(e, atStart: false)
                }
            }
        }
    }
}
