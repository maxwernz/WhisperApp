import Cocoa
import ApplicationServices

struct InputInjector {
    func inject(_ text: String) {
        // We will use the clipboard method as it is faster and more reliable for longer text.
        // 1. Get current clipboard content (to restore later - optional, maybe skip for MVP)
        // 2. Set clipboard to new text
        // 3. Simulate Cmd+V
        
        let pasteboard = NSPasteboard.general
        let previousChangeCount = pasteboard.changeCount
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
}
