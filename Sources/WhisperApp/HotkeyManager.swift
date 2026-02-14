import HotKey
import Carbon

@MainActor
final class HotkeyManager {
    private var hotKey: HotKey?
    var onKeyDown: (() -> Void)?
    
    init() {
        // Register F1 key. 
        // Virtual key code for F1 is 122 (kVK_F1)
        // We can also use HotKey(key: .f1, modifiers: []) if the library supports it directly via Key enum. 
        // Checking library usage... standard is using Key enum.
        
        hotKey = HotKey(key: .f1, modifiers: [])
        
        hotKey?.keyDownHandler = { [weak self] in
            print("F1 pressed")
            self?.onKeyDown?()
        }
    }
}
