import CoreGraphics
import HostPolicy

enum CurrentDesktop {
    static var unlocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return DesktopSession.isUnlocked(
            onConsole: session?[kCGSessionOnConsoleKey as String],
            locked: session?["CGSSessionScreenIsLocked"]
        )
    }
}
