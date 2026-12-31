import AppKit
import Observation
import ServiceManagement

/// Whether Daylight opens by itself when you log in.
@Observable
final class LoginItem {
    static let shared = LoginItem()
    private(set) var isOn = SMAppService.mainApp.status == .enabled
    /// What to do when macOS wants a word first.
    private(set) var advice: String?

    func set(_ wanted: Bool) {
        advice = nil
        do {
            if wanted { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { advice = error.localizedDescription }
        refresh()
        if wanted, !isOn, SMAppService.mainApp.status == .requiresApproval {
            advice = "Turn on Daylight in System Settings > General > Login Items."
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    /// It can also be changed in System Settings.
    func refresh() { isOn = SMAppService.mainApp.status == .enabled }

    /// Whether this launch was macOS starting up and not somebody opening the app.
    static var openedThisLaunch: Bool {
        let event = NSAppleEventManager.shared().currentAppleEvent
        if event?.eventID == kAEOpenApplication, event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem { return true }
        // macOS doesn't always say. Finder opens at login too, so opening right behind it means the same.
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        return shared.isOn && isRightAfterLogin(finderOpened: finder.flatMap { started($0.processIdentifier) }, now: .now)
    }

    static func isRightAfterLogin(finderOpened: Date?, now: Date) -> Bool {
        // Not knowing, it shows the window: one too many is better than one that never comes.
        guard let finderOpened else { return false }
        return now.timeIntervalSince(finderOpened) < 45
    }

    /// When a process began. macOS keeps this even for Finder, which has no launch date of its own.
    static func started(_ process: pid_t) -> Date? {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride, name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, process]
        guard sysctl(&name, u_int(name.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let time = info.kp_proc.p_starttime
        return time.tv_sec > 0 ? Date(timeIntervalSince1970: Double(time.tv_sec)) : nil
    }
}
