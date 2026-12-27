import Foundation

public enum DesktopSession {
    /// macOS may omit the lock flag on an unlocked desktop. If the session
    /// isn't on the console or the flag is unreadable, keep media paused.
    public static func isUnlocked(onConsole: Any?, locked: Any?) -> Bool {
        guard (onConsole as? NSNumber)?.boolValue == true else { return false }
        guard let locked else { return true }
        return (locked as? NSNumber)?.boolValue == false
    }
}
