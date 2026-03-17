import Cocoa
import ApplicationServices

struct InputInjector {
    func inject(_ text: String) {
        guard !text.isEmpty else { return }
        // We will use the clipboard method as it is faster and more reliable for longer text.
        // 1. Get current clipboard content (to restore later - optional, maybe skip for MVP)
        // 2. Set clipboard to new text
        // 3. Simulate Cmd+V
        
        let pasteboard = NSPasteboard.general
        _ = pasteboard.changeCount
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        // Simulate Cmd+V
        let source = CGEventSource(stateID: .hidSystemState)
        
        let vKeyCode: CGKeyCode = 9 // 9 is 'v' in standard QWERTY
        
        let cmdVDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        cmdVDown?.flags = .maskCommand
        
        let cmdVUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        cmdVUp?.flags = .maskCommand
        
        cmdVDown?.post(tap: .cghidEventTap)
        cmdVUp?.post(tap: .cghidEventTap)
    }

    func replace(previousText: String, with newText: String) {
        if newText.hasPrefix(previousText) {
            let suffix = String(newText.dropFirst(previousText.count))
            inject(suffix)
            return
        }

        if !previousText.isEmpty {
            sendBackspaces(count: previousText.count)
        }

        inject(newText)
    }

    private func sendBackspaces(count: Int) {
        guard count > 0 else { return }
        let source = CGEventSource(stateID: .hidSystemState)
        let deleteKey: CGKeyCode = 51

        for _ in 0..<count {
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: deleteKey, keyDown: true)
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: deleteKey, keyDown: false)
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }
}
