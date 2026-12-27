import HostPolicy
import Testing

@Test func lockedConsoleWaitsBeforeStartingMedia() {
    var gate = DesktopGate(deadline: 120)
    let unlocked = DesktopSession.isUnlocked(onConsole: 1, locked: 1)
    #expect(gate.check(unlocked: unlocked, now: 0) == .wait)
    #expect(!gate.running)
}

@Test func unlockedConsoleAcceptsCalls() {
    #expect(DesktopSession.isUnlocked(onConsole: true, locked: false))
    #expect(DesktopSession.isUnlocked(onConsole: 1, locked: nil))
}

@Test func unavailableDesktopIsNotReportedAsUnlocked() {
    #expect(!DesktopSession.isUnlocked(onConsole: false, locked: false))
    #expect(!DesktopSession.isUnlocked(onConsole: nil, locked: nil))
    #expect(!DesktopSession.isUnlocked(onConsole: true, locked: "unknown"))
}
