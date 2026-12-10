import Foundation
import AppKit
import SwiftUI
import ImageIO
import Combine
import CryptoKit
import UniformTypeIdentifiers

// MARK: - Entry model

struct Entry: Identifiable, Equatable {
    var id: String              // file name without ".md"
    var date: Date
    var mood: String = ""
    var tags: [String] = []
    var photos: [String] = []   // file names inside the Photos folder
    var text: String = ""

    /// First few lines only: the list never needs to scan a whole long entry.
    private var lines: [String] {
        text.prefix(400).split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
    }

    var title: String {
        let first = lines.first ?? ""
        let cleaned = first.trimmingCharacters(in: CharacterSet(charactersIn: "# \t"))
        return cleaned.isEmpty ? "Blank page" : cleaned
    }

    var preview: String {
        lines.dropFirst().prefix(3).joined(separator: " ")
    }

    var wordCount: Int {
        text.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" }).count
    }
}

// MARK: - Reading / writing entry files (Markdown with a small header)

enum EntryFile {
    static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func encode(_ e: Entry) -> String {
        var s = "---\n"
        s += "date: \(iso.string(from: e.date))\n"
        s += "mood: \(e.mood)\n"
        s += "tags: \(e.tags.joined(separator: ", "))\n"
        s += "photos: \(e.photos.joined(separator: ", "))\n"
        s += "---\n\n"
        s += e.text
        return s
    }

    static func list(_ value: String) -> [String] {
        value.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// A photo reference is only accepted if it is a plain image file name.
    /// This stops a tampered entry file from pointing at other files on the Mac
    /// (which could then be opened or moved to the Trash by the app).
    static func safePhotoName(_ name: String) -> Bool {
        if name.isEmpty || name.hasPrefix(".") { return false }
        if name.contains("/") || name.contains(":") || name.contains("\\") { return false }
        if (name as NSString).lastPathComponent != name { return false }
        let ext = (name as NSString).pathExtension
        guard !ext.isEmpty, let type = UTType(filenameExtension: ext) else { return false }
        return type.conforms(to: .image)
    }

    static func decode(id: String, content: String, fallbackDate: Date) -> Entry {
        var e = Entry(id: id, date: fallbackDate)
        guard content.hasPrefix("---\n") else {
            e.text = content
            return e
        }
        let rest = content.dropFirst(4)
        guard let end = rest.range(of: "\n---") else {
            e.text = content
            return e
        }
        let header = rest[rest.startIndex..<end.lowerBound]
        var body = String(rest[end.upperBound...])
        var stripped = 0
        while stripped < 2 && body.hasPrefix("\n") {
            body.removeFirst()
            stripped += 1
        }
        e.text = body

        for line in header.split(separator: "\n") {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            switch key {
            case "date":
                if let d = iso.date(from: value) { e.date = d }
            case "mood":
                e.mood = value
            case "tags":
                e.tags = list(value)
            case "photos":
                e.photos = list(value).filter { safePhotoName($0) }
            default:
                break
            }
        }
        return e
    }
}

// MARK: - Store

/// Window state (search text, filters, calendar month) shared by the views.
final class UIState: ObservableObject {
    static let shared = UIState()

    /// True while the window is in full screen (the window buttons are hidden then).
    @Published var isFullScreen = false
    private var fullScreenObservers: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default
        fullScreenObservers.append(center.addObserver(
            forName: NSWindow.didEnterFullScreenNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.isFullScreen = true
        })
        fullScreenObservers.append(center.addObserver(
            forName: NSWindow.didExitFullScreenNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.isFullScreen = false
        })
    }

    @Published var search = ""
    @Published var tagFilter = ""
    @Published var dayFilter: Date? = nil
    @Published var month = Date()
    @Published var tagText = ""
    @Published var confirmDelete = false
    @Published var deleteTarget: String?
    @Published var showSidebar = true
    /// Variety of English used by Reword, spelling and grammar:
    /// "british-posh" (default), "british-plain" or "american".
    @Published var englishStyle: String = UserDefaults.standard.string(forKey: "englishStyle") ?? "british-posh" {
        didSet {
            UserDefaults.standard.set(englishStyle, forKey: "englishStyle")
            WritingHelp.applyLanguage()
        }
    }
    // Page style (saved between launches)
    @Published var justified: Bool = UserDefaults.standard.bool(forKey: "pageJustified") {
        didSet { UserDefaults.standard.set(justified, forKey: "pageJustified") }
    }
    @Published var firstLineIndent: Bool = UserDefaults.standard.bool(forKey: "pageFirstLineIndent") {
        didSet { UserDefaults.standard.set(firstLineIndent, forKey: "pageFirstLineIndent") }
    }
    @Published var paragraphSpacing: Double = (UserDefaults.standard.object(forKey: "pageParagraphSpacing") as? Double) ?? 0 {
        didSet { UserDefaults.standard.set(paragraphSpacing, forKey: "pageParagraphSpacing") }
    }
    @Published var showThemes = false
    @Published var showCheck = false
    @Published var showStatus = false
    @Published var issues: [WritingHelp.Issue] = []
    @Published var helpMessage: String?
    // Lock screen fields (cleared as soon as they are used)
    @Published var pass1 = ""
    @Published var pass2 = ""
    /// The passphrase box on the lock screen stays hidden until it is asked for.
    @Published var showPassField = false
    // Reword card: "" hidden, "working", "done", "error", "moved"
    @Published var rewordState = ""
    @Published var rewordText = ""
    var rewordOriginal = ""
    var rewordLocation = 0
    var rewordLength = 0
    @Published var theme: String = Theme.currentName {
        didSet {
            Theme.currentName = theme
            UserDefaults.standard.set(theme, forKey: "theme")
        }
    }
    @Published var showDatePicker = false
    /// True while the person is typing: the controls around the page fade back.
    @Published var chromeDim = false

    private var typingReset: DispatchWorkItem?

    func noteTyping() {
        if !chromeDim { chromeDim = true }
        typingReset?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.chromeDim = false
        }
        typingReset = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: item)
    }
}

final class DiaryStore: ObservableObject {
    static let shared = DiaryStore()

    @Published var entries: [Entry] = []
    @Published var selection: String?
    @Published var localFolder: URL
    @Published var driveFolder: URL?
    @Published var status: String = ""
    /// Set when writing to disk fails, so the window can show a clear warning.
    @Published var saveError: String?

    /// "unlocked": the diary is open. "locked": encrypted and waiting for Touch ID or the
    /// passphrase. "setup": asking whether to turn on lock and encryption.
    @Published var lockState = "locked"
    @Published var lockMessage = ""
    /// True when the lock screen should ask for Touch ID by itself (at launch).
    var promptOnAppear = true
    private var authInProgress = false
    private var lastAuthEnd = Date.distantPast
    private var authCancelledBySwitch = false
    private var sessionStarted = false
    private var backgroundSince: Date?
    /// Minutes without any typing or clicking before the diary locks itself (0 = never).
    @Published var autoLockMinutes: Int = (UserDefaults.standard.object(forKey: "autoLockMinutes") as? Int) ?? 5 {
        didSet { UserDefaults.standard.set(autoLockMinutes, forKey: "autoLockMinutes") }
    }
    private var lastActivity = Date()
    private var idleTimer: Timer?
    private var eventMonitor: Any?
    private var lockObservers: [NSObjectProtocol] = []
    private static let skippedKey = "skippedLockSetup"

    var keyFileURL: URL { localFolder.appendingPathComponent("diary.key") }
    /// Encryption is on for this diary folder when its key file exists.
    var encryptionOn: Bool { FileManager.default.fileExists(atPath: keyFileURL.path) }
    var safetyCopyURL: URL {
        localFolder.deletingLastPathComponent().appendingPathComponent("Diary safety copy (NOT encrypted)")
    }

    private var pending: [String: DispatchWorkItem] = [:]
    /// Entries that exist only in memory so far (blank pages not yet written to disk).
    private var unsaved = Set<String>()
    /// When each entry first got an unsaved change (used to force a save during long typing).
    private var dirtySince: [String: Date] = [:]
    /// Entries whose previous version was already copied to Backups in this session.
    private var backedUp = Set<String>()
    /// True when a Google Drive copy was missed and a catch-up sync is needed.
    private var needsDriveSync = false
    /// Google Drive copies are made on this background queue so typing never waits for Drive.
    private let driveQueue = DispatchQueue(label: "local.mydiary.drive")
    /// What this app last put on Drive for each file (only used on driveQueue).
    private var lastPushed: [String: Int] = [:]
    /// Files deleted here whose Drive copy could not be removed yet. Without this list
    /// the next sync would bring a deleted entry back.
    private var tombstones: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "deletedPaths") ?? [])
    /// Set while saving is failing, so a failing disk is retried calmly, not on every key press.
    private var failingSince: Date?
    private var lastAlert: Date?
    private var resignObserver: NSObjectProtocol?
    private var closeObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?

    private static let localKey = "localFolder"
    private static let driveKey = "driveFolder"

    init() {
        let defaults = UserDefaults.standard
        // macOS can save pictures of an app's windows to disk to restore them later.
        // For a private diary that is switched off, and anything saved earlier is removed.
        defaults.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        defaults.set(true, forKey: "ApplePersistenceIgnoreState")
        if let bundleID = Bundle.main.bundleIdentifier {
            let saved = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Saved Application State")
                .appendingPathComponent(bundleID + ".savedState")
            try? FileManager.default.removeItem(at: saved)
        }
        try? FileManager.default.removeItem(
            at: FileManager.default.temporaryDirectory.appendingPathComponent("MyDiary-open"))
        if let p = defaults.string(forKey: DiaryStore.localKey) {
            localFolder = URL(fileURLWithPath: p)
        } else {
            localFolder = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Documents")
                .appendingPathComponent("Diary")
        }
        if let p = defaults.string(forKey: DiaryStore.driveKey) {
            driveFolder = URL(fileURLWithPath: p)
        }

        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            self.flush()
            self.clearTempPhotos()
            // Give a Google Drive copy that is still in progress up to 3 seconds to finish.
            let group = DispatchGroup()
            group.enter()
            self.driveQueue.async { group.leave() }
            _ = group.wait(timeout: .now() + 3)
        }

        // Save when a window is closed.
        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.flush()
        }

        // Also save the moment you switch to another app.
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.flush()
        }

        // Lock when the screen sleeps or the Mac session is locked or switched.
        let wsCenter = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.willSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            lockObservers.append(wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.lock(askOnReturn: true)
            })
        }
        // Lock when the Mac's screen is locked (Ctrl-Cmd-Q, hot corner, lock screen).
        lockObservers.append(DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main
        ) { [weak self] _ in
            self?.lock(askOnReturn: true)
        })
        // Lock after 5 minutes in the background.
        lockObservers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.backgroundSince = Date()
        })
        lockObservers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            guard let self = self else { return }
            for window in NSApp.windows { window.isRestorable = false }
            let limit = Double(self.autoLockMinutes) * 60
            if limit > 0, let since = self.backgroundSince, Date().timeIntervalSince(since) > limit {
                self.lock(askOnReturn: true)
            }
            self.backgroundSince = nil
            // Coming back to a diary that locked itself: ask for Touch ID straight away.
            // (Not right after the fingerprint dialog itself closed, or cancelling it
            // would just open it again.)
            if self.lockState == "locked" && Date().timeIntervalSince(self.lastAuthEnd) > 2 {
                self.promptOnAppear = false
                self.unlockWithTouchID()
            }
        })

        // If you switch to another app while the fingerprint dialog is showing, take the
        // dialog away instead of letting it follow you. It comes back when you return.
        lockObservers.append(wsCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let self = self, self.authInProgress else { return }
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            if app.bundleIdentifier != Bundle.main.bundleIdentifier && app.activationPolicy == .regular {
                self.authCancelledBySwitch = true
                Vault.cancelAuthentication()
            }
        })

        // Lock after a period with no typing, clicking or scrolling in the app.
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]
        ) { [weak self] event in
            self?.lastActivity = Date()
            return event
        }
        let timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            self?.checkIdle()
        }
        timer.tolerance = 10
        idleTimer = timer

        enterFolder()
    }

    private func checkIdle() {
        guard autoLockMinutes > 0, lockState == "unlocked", encryptionOn else { return }
        if Date().timeIntervalSince(lastActivity) > Double(autoLockMinutes) * 60 {
            // If you are away while the app is in front, wait for you to press the
            // fingerprint button; if the app is in the background, ask when you come back.
            lock(askOnReturn: !NSApp.isActive)
        }
    }

    // MARK: Lock and encryption

    /// Decides what to show for the current diary folder: lock screen, setup, or the diary.
    private func enterFolder() {
        Vault.key = nil
        sessionStarted = false
        if encryptionOn {
            lockMessage = ""
            lockState = "locked"
        } else if UserDefaults.standard.bool(forKey: DiaryStore.skippedKey) {
            lockState = "unlocked"
            startSession()
        } else {
            lockMessage = ""
            lockState = "setup"
        }
    }

    private func startSession() {
        sessionStarted = true
        load()
        if driveFolder != nil { syncAll() }
        pruneBackups()
        openToday()
    }

    /// "Not now" on the setup screen: keep using the diary without lock or encryption.
    func skipSetup() {
        UserDefaults.standard.set(true, forKey: DiaryStore.skippedKey)
        lockState = "unlocked"
        if !sessionStarted { startSession() }
    }

    /// Opens the setup screen from Settings.
    func showSetup() {
        guard !encryptionOn else { return }
        flush()
        lockMessage = ""
        lockState = "setup"
    }

    /// Turns on lock and encryption with a new passphrase and encrypts everything.
    func setUp(passphrase: String) {
        guard !encryptionOn else { return }
        flush()
        if failingSince != nil {
            lockMessage = "Saving is failing right now, so encryption was not turned on."
            return
        }
        guard Vault.selfTest() else {
            lockMessage = "The encryption self-test failed on this Mac, so nothing was changed."
            return
        }
        guard makeSafetyCopy() else {
            lockMessage = "Could not make the safety copy first, so nothing was changed."
            return
        }
        let k = SymmetricKey(size: .bits256)
        let id = UUID().uuidString
        do {
            try FileManager.default.createDirectory(at: localFolder, withIntermediateDirectories: true)
            try Vault.writeKeyFile(at: keyFileURL, key: k, passphrase: passphrase, id: id)
        } catch {
            lockMessage = "Could not create the key file, so nothing was changed."
            return
        }
        Vault.storeInKeychain(k, id: id)
        Vault.key = k
        lastActivity = Date()
        let problems = encryptEverything()
        if problems == 0 { UserDefaults.standard.set(true, forKey: "format2-" + id) }
        Thumbs.cache.removeAllObjects()
        lockMessage = ""
        lockState = "unlocked"
        startSession()
        if problems > 0 {
            saveError = "\(problems) file(s) could not be encrypted and were left as they are. Your text is not lost; they are also in the safety copy."
        } else {
            status = "Lock and encryption are on"
        }
    }

    /// Plain copy of the diary next to the diary folder, made once before encrypting.
    private func makeSafetyCopy() -> Bool {
        let fm = FileManager.default
        let subs = ["Entries", "Photos", "Research/Entries", "Research/Photos"].filter {
            fm.fileExists(atPath: localFolder.appendingPathComponent($0).path)
        }
        var hasFiles = false
        for sub in subs where !fileNames(in: localFolder.appendingPathComponent(sub)).isEmpty { hasFiles = true }
        if !hasFiles { return true }   // nothing written yet, nothing to protect
        let dest = safetyCopyURL
        if fm.fileExists(atPath: dest.path) { return true }   // an earlier copy is still there
        do {
            for sub in subs {
                let to = dest.appendingPathComponent(sub)
                try fm.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.copyItem(at: localFolder.appendingPathComponent(sub), to: to)
            }
            return true
        } catch {
            return false
        }
    }

    /// Encrypts one file in place. The encrypted bytes are proven to decrypt back to the
    /// original before the file is replaced. Returns false if the file was left untouched.
    private func encryptFile(_ url: URL) -> Bool {
        guard let k = Vault.key, let stored = try? Data(contentsOf: url) else { return false }
        let name = url.lastPathComponent
        var plain = stored
        if Vault.isEncrypted(stored) {
            if !Vault.isFormat1(stored) { return true }           // already in the current format
            guard let opened = try? Vault.open(stored, with: k) else { return false }
            plain = opened                                         // older format: re-seal under its name
        }
        guard let sealed = try? Vault.seal(plain, with: k, name: name),
              let back = try? Vault.open(sealed, with: k, name: name), back == plain else { return false }
        do {
            try sealed.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Encrypts every plain file of both journals and the backups. Returns the number of problems.
    private func encryptEverything() -> Int {
        var problems = 0
        for sub in ["Entries", "Photos", "Research/Entries", "Research/Photos", "Backups"] {
            let dir = localFolder.appendingPathComponent(sub)
            for n in fileNames(in: dir) {
                if !encryptFile(dir.appendingPathComponent(n)) { problems += 1 }
            }
        }
        return problems
    }

    /// Lock ("log out"): save, forget the key and everything that was decrypted.
    func lock(askOnReturn: Bool = false) {
        guard encryptionOn, lockState == "unlocked" else { return }
        flush()
        if failingSince != nil {
            saveError = "My Diary did not lock because your latest text could not be saved yet. Fix the problem (see Settings) and lock again."
            return
        }
        for item in pending.values { item.cancel() }
        pending.removeAll()
        dirtySince.removeAll()
        unsaved.removeAll()
        Vault.key = nil
        entries = []
        selection = nil
        reindex()
        Thumbs.cache.removeAllObjects()
        clearTempPhotos()
        let ui = UIState.shared
        ui.search = ""
        ui.tagText = ""
        ui.rewordState = ""
        ui.rewordText = ""
        ui.rewordOriginal = ""
        ui.issues = []
        ui.showCheck = false
        ui.pass1 = ""
        ui.pass2 = ""
        ui.showPassField = false
        status = ""
        lockMessage = ""
        // The locked screen always goes straight to the fingerprint (no extra click).
        promptOnAppear = true
        sessionStarted = false
        lockState = "locked"
    }

    /// Unlock with Touch ID (or the Mac password), using the key kept in this Mac's Keychain.
    func unlockWithTouchID() {
        guard lockState == "locked", !authInProgress, let kf = Vault.readKeyFile(keyFileURL) else { return }
        authInProgress = true
        Vault.authenticate(reason: "unlock your diary") { [weak self] ok in
            guard let self = self else { return }
            self.authInProgress = false
            self.lastAuthEnd = Date()
            guard self.lockState == "locked" else { return }
            if !ok {
                if self.authCancelledBySwitch {
                    // You moved to another app: stay locked quietly.
                    self.authCancelledBySwitch = false
                    self.lastAuthEnd = Date.distantPast   // ask again when you come back
                    return
                }
                // Fingerprint failed or was cancelled: now offer the passphrase.
                UIState.shared.showPassField = true
                self.lockMessage = ""
                return
            }
            self.authCancelledBySwitch = false
            if let k = Vault.loadFromKeychain(id: kf.id), Vault.verify(k, keyFile: kf) {
                self.finishUnlock(k)
            } else {
                UIState.shared.showPassField = true
                self.lockMessage = "Type your passphrase once. After that your fingerprint will work on this Mac."
            }
        }
    }

    /// Unlock with the passphrase. Returns false when it is wrong.
    @discardableResult
    func unlock(passphrase: String) -> Bool {
        guard lockState == "locked", let kf = Vault.readKeyFile(keyFileURL) else { return false }
        guard let k = try? Vault.unwrap(kf, passphrase: passphrase) else {
            lockMessage = "That passphrase is not correct."
            return false
        }
        Vault.storeInKeychain(k, id: kf.id)
        finishUnlock(k)
        return true
    }

    /// Re-seals files written in the older format so each is tied to its own name.
    private func upgradeFormatIfNeeded() {
        guard Vault.key != nil, let kf = Vault.readKeyFile(keyFileURL) else { return }
        let flag = "format2-" + kf.id
        if UserDefaults.standard.bool(forKey: flag) { return }
        var problems = 0
        for sub in ["Entries", "Photos", "Research/Entries", "Research/Photos"] {
            let dir = localFolder.appendingPathComponent(sub)
            for n in fileNames(in: dir) {
                if !encryptFile(dir.appendingPathComponent(n)) { problems += 1 }
            }
        }
        if problems == 0 { UserDefaults.standard.set(true, forKey: flag) }
    }

    private func finishUnlock(_ k: SymmetricKey) {
        lastActivity = Date()
        Vault.key = k
        upgradeFormatIfNeeded()
        lockMessage = ""
        lockState = "unlocked"
        startSession()
    }

    /// Protects the same diary key with a new passphrase.
    func changePassphrase(to newPassphrase: String) -> Bool {
        guard lockState == "unlocked", let k = Vault.key, let kf = Vault.readKeyFile(keyFileURL) else { return false }
        do {
            try Vault.writeKeyFile(at: keyFileURL, key: k, passphrase: newPassphrase, id: kf.id)
            status = "Passphrase changed"
            if driveFolder != nil { syncAll() }
            return true
        } catch {
            status = "Passphrase was NOT changed"
            return false
        }
    }

    /// For a new Mac: fetch the key file of an existing encrypted diary from Google Drive.
    func restoreFromDrive() {
        guard !encryptionOn else { return }
        guard let drive = DiaryStore.detectGoogleDrive() else {
            lockMessage = "Google Drive was not found. Install Google Drive for desktop, sign in, and try again."
            return
        }
        let remoteKey = drive.appendingPathComponent("diary.key")
        guard FileManager.default.fileExists(atPath: remoteKey.path) else {
            lockMessage = "No encrypted diary was found in Google Drive."
            return
        }
        do {
            try FileManager.default.createDirectory(at: localFolder, withIntermediateDirectories: true)
            let data = try Data(contentsOf: remoteKey)
            try data.write(to: keyFileURL, options: .atomic)
        } catch {
            lockMessage = "Could not copy the key file from Google Drive."
            return
        }
        driveFolder = drive
        UserDefaults.standard.set(drive.path, forKey: DiaryStore.driveKey)
        promptOnAppear = false
        UIState.shared.showPassField = true
        lockMessage = "Found your diary. Type its passphrase to open it."
        lockState = "locked"
    }

    /// Writes readable copies of every entry and photo to a folder you choose.
    func exportPlain(to dest: URL) -> Int {
        guard lockState == "unlocked" else { return 0 }
        flush()
        let fm = FileManager.default
        var count = 0
        for (journalName, prefix) in [("Personal", ""), ("Research", "Research/")] {
            for kind in ["Entries", "Photos"] {
                let from = localFolder.appendingPathComponent(prefix + kind)
                let to = dest.appendingPathComponent(journalName).appendingPathComponent(kind)
                let names = fileNames(in: from)
                if names.isEmpty { continue }
                try? fm.createDirectory(at: to, withIntermediateDirectories: true)
                for n in names {
                    guard let data = try? Data(contentsOf: from.appendingPathComponent(n)),
                          let plain = Vault.readable(data, name: n) else { continue }
                    if (try? plain.write(to: to.appendingPathComponent(n), options: .atomic)) != nil { count += 1 }
                }
            }
        }
        return count
    }

    // Photos are decrypted to a temporary folder only when you open one in Preview.
    private var tempPhotoDir: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("MyDiary-open")
    }

    private func clearTempPhotos() {
        try? FileManager.default.removeItem(at: tempPhotoDir)
    }

    func openPhoto(_ name: String) {
        guard EntryFile.safePhotoName(name) else { return }
        let url = photoURL(name)
        guard let data = try? Data(contentsOf: url) else { return }
        if !Vault.isEncrypted(data) {
            NSWorkspace.shared.open(url)
            return
        }
        guard let plain = Vault.readable(data, name: name) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: tempPhotoDir, withIntermediateDirectories: true)
        let out = tempPhotoDir.appendingPathComponent(name)
        if (try? plain.write(to: out, options: .atomic)) != nil {
            NSWorkspace.shared.open(out)
        }
    }

    /// Opens today's page, creating a blank one if nothing was written today.
    func openToday() {
        guard lockState == "unlocked" else { return }
        let cal = Calendar.current
        if let e = entries.first(where: { cal.isDateInToday($0.date) }) {
            selection = e.id
        } else {
            newEntry()
        }
    }


    // Two separate journals. "Personal" lives directly in the diary folder (where the
    // first entries already are); "Research" lives in its own "Research" subfolder.
    static let journals = ["Personal", "Research"]
    @Published private(set) var journal: String = {
        let saved = UserDefaults.standard.string(forKey: "journal") ?? "Personal"
        return DiaryStore.journals.contains(saved) ? saved : "Personal"
    }()

    /// Path of a file relative to the diary folder, for the journal that is open.
    private func rel(_ path: String) -> String {
        journal == "Personal" ? path : journal + "/" + path
    }

    var entriesDir: URL { localFolder.appendingPathComponent(rel("Entries")) }
    var photosDir: URL { localFolder.appendingPathComponent(rel("Photos")) }

    func switchJournal(_ name: String) {
        guard lockState == "unlocked" else { return }
        guard DiaryStore.journals.contains(name), name != journal else { return }
        flush()                 // everything of the current journal is written first
        unsaved.removeAll()
        entries = []
        selection = nil
        journal = name
        UserDefaults.standard.set(name, forKey: "journal")
        load()
        openToday()
    }

    func photoURL(_ name: String) -> URL { photosDir.appendingPathComponent(name) }

    // Derived data for the sidebar. Rebuilt only when it can actually change
    // (entries added/removed, dates or tags edited), never on ordinary typing.
    private(set) var allTags: [String] = []
    private(set) var markedDays: Set<DateComponents> = []
    private(set) var streak: Int = 0

    private func reindex() {
        let cal = Calendar.current
        var tags = Set<String>()
        var marked = Set<DateComponents>()
        var written = Set<Date>()
        for e in entries {
            for t in e.tags { tags.insert(t) }
            marked.insert(cal.dateComponents([.year, .month, .day], from: e.date))
            if !e.text.isEmpty { written.insert(cal.startOfDay(for: e.date)) }
        }
        var day = cal.startOfDay(for: Date())
        var n = 0
        if !written.contains(day), let y = cal.date(byAdding: .day, value: -1, to: day) { day = y }
        while written.contains(day) {
            n += 1
            guard let p = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = p
        }
        objectWillChange.send()
        allTags = tags.sorted()
        markedDays = marked
        streak = n
    }

    // MARK: Loading

    func load() {
        let fm = FileManager.default
        try? fm.createDirectory(at: entriesDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: photosDir, withIntermediateDirectories: true)

        let files = (try? fm.contentsOfDirectory(at: entriesDir, includingPropertiesForKeys: [.creationDateKey])) ?? []
        var loaded: [Entry] = []
        var unreadable = 0
        for url in files where url.pathExtension == "md" {
            guard let data = try? Data(contentsOf: url) else { continue }
            guard let plain = Vault.readable(data, name: url.lastPathComponent) else {
                unreadable += 1      // encrypted with a different key: left untouched
                continue
            }
            guard let content = String(data: plain, encoding: .utf8) else { continue }
            if Vault.key != nil && !Vault.isEncrypted(data) {
                _ = encryptFile(url)   // a plain file that arrived later (e.g. from Drive)
            }
            let values = try? url.resourceValues(forKeys: [.creationDateKey])
            let created = values?.creationDate ?? Date()
            let id = url.deletingPathExtension().lastPathComponent
            loaded.append(EntryFile.decode(id: id, content: content, fallbackDate: created))
        }
        let onDisk = Set(loaded.map { $0.id })
        let keep = entries.filter { unsaved.contains($0.id) && !onDisk.contains($0.id) }
        entries = (loaded + keep).sorted { $0.date > $1.date }
        reindex()
        if unreadable > 0 {
            status = "\(unreadable) entries could not be opened with this diary's key"
        }
        let current = selection
        if current == nil || !entries.contains(where: { $0.id == current }) {
            selection = entries.first?.id
        }
    }

    // MARK: Editing

    func binding(for id: String) -> Binding<Entry> {
        Binding<Entry>(
            get: { [weak self] in
                self?.entries.first(where: { $0.id == id }) ?? Entry(id: id, date: Date())
            },
            set: { [weak self] newValue in
                self?.update(newValue)
            }
        )
    }

    func newEntry(on day: Date? = nil) {
        guard lockState == "unlocked" else { return }
        let cal = Calendar.current
        var date = Date()
        if let day = day, !cal.isDateInToday(day) {
            let t = cal.dateComponents([.hour, .minute, .second], from: Date())
            date = cal.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: t.second ?? 0, of: day) ?? day
        }
        if let blank = entries.first(where: {
            cal.isDate($0.date, inSameDayAs: date) && $0.text.isEmpty && $0.photos.isEmpty
        }) {
            selection = blank.id
            return
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd_HHmmss"
        var id = f.string(from: date)
        while entries.contains(where: { $0.id == id }) { id += "-2" }

        let e = Entry(id: id, date: date)
        unsaved.insert(id)
        entries.append(e)
        entries.sort { $0.date > $1.date }
        reindex()
        selection = id
    }

    func update(_ e: Entry) {
        guard let i = entries.firstIndex(where: { $0.id == e.id }) else { return }
        if entries[i] == e { return }
        let old = entries[i]
        let dateChanged = old.date != e.date
        let indexChanged = dateChanged || old.tags != e.tags || old.text.isEmpty != e.text.isEmpty
        entries[i] = e
        if dateChanged { entries.sort { $0.date > $1.date } }
        if indexChanged { reindex() }
        scheduleSave(e.id)
    }

    func delete(_ id: String) {
        pending[id]?.cancel()
        pending[id] = nil
        unsaved.remove(id)
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        let e = entries[i]
        entries.remove(at: i)
        reindex()
        if selection == id { selection = entries.first?.id }

        remove(relative: rel("Entries/\(e.id).md"))
        for p in e.photos { remove(relative: rel("Photos/\(p)")) }
        status = "Entry moved to Trash"
    }

    func addPhotos(_ urls: [URL], to id: String) {
        guard var e = entries.first(where: { $0.id == id }) else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: photosDir, withIntermediateDirectories: true)
        for src in urls {
            let ext = src.pathExtension.lowercased()
            let name = "\(id)_\(UUID().uuidString.prefix(8)).\(ext)"
            guard EntryFile.safePhotoName(name) else {
                status = "Not added: \(src.lastPathComponent) is not an image"
                continue
            }
            do {
                if encryptionOn != (Vault.key != nil) { throw VaultError.crypto }
                var data = try Data(contentsOf: src)
                if let k = Vault.key { data = try Vault.seal(data, with: k, name: name) }
                try data.write(to: photosDir.appendingPathComponent(name), options: .atomic)
                e.photos.append(name)
                mirror(relative: rel("Photos/\(name)"))
            } catch {
                status = "Could not add photo: \(error.localizedDescription)"
            }
        }
        update(e)
    }

    func removePhoto(_ name: String, from id: String) {
        guard var e = entries.first(where: { $0.id == id }) else { return }
        e.photos.removeAll { $0 == name }
        update(e)
        remove(relative: rel("Photos/\(name)"))
    }

    // MARK: Saving

    private func scheduleSave(_ id: String, delay: Double = 1.0) {
        let now = Date()
        if dirtySince[id] == nil { dirtySince[id] = now }
        // While saving is failing, keep one retry every 30 seconds instead of trying
        // (and warning) on every key press.
        if failingSince != nil && delay <= 1.0 {
            if pending[id] == nil { scheduleSave(id, delay: 30) }
            return
        }
        // Normally the save happens one second after you stop typing. If you type
        // without pausing, it is forced every five seconds anyway.
        if delay <= 1.0, let since = dirtySince[id], now.timeIntervalSince(since) >= 5 {
            pending[id]?.cancel()
            saveNow(id)
            return
        }
        pending[id]?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveNow(id)
        }
        pending[id] = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }

    private func saveNow(_ id: String) {
        pending[id] = nil
        dirtySince[id] = nil
        guard let e = entries.first(where: { $0.id == id }) else { return }
        write(e)
    }

    /// Save everything that is still waiting to be written.
    func flush() {
        for id in Array(pending.keys) {
            pending[id]?.cancel()
            saveNow(id)
        }
    }

    private func timeString() -> String {
        let f = DateFormatter()
        f.timeStyle = .short
        return f.string(from: Date())
    }

    private func write(_ e: Entry) {
        let url = entriesDir.appendingPathComponent(e.id + ".md")
        do {
            try FileManager.default.createDirectory(at: entriesDir, withIntermediateDirectories: true)
            let fm = FileManager.default
            // Safety rule: an encrypted diary is only written with its key in memory,
            // and a key is only used in the folder it belongs to.
            if encryptionOn != (Vault.key != nil) { throw VaultError.crypto }
            let plainData = Data(EntryFile.encode(e).utf8)
            var newData = plainData
            if let k = Vault.key {
                let fileName = e.id + ".md"
                newData = try Vault.seal(plainData, with: k, name: fileName)
                guard try Vault.open(newData, with: k, name: fileName) == plainData else { throw VaultError.verify }
            }
            if fm.fileExists(atPath: url.path) {
                // Keep the previous version: once per session, and again whenever a
                // save would make the entry much shorter (e.g. text deleted by accident).
                let attrs = try? fm.attributesOfItem(atPath: url.path)
                let oldSize = (attrs?[.size] as? NSNumber)?.intValue ?? 0
                if !backedUp.contains(e.id) || oldSize > newData.count + 200 {
                    backup(url)
                }
            }
            backedUp.insert(e.id)
            // Atomic: the new file fully replaces the old one or not at all, so a crash
            // or power cut during saving cannot leave a half-written entry.
            try newData.write(to: url, options: .atomic)
            unsaved.remove(e.id)
            failingSince = nil
            status = driveFolder == nil ? "Saved \(timeString())" : "Saved + Google Drive \(timeString())"
            mirror(relative: rel("Entries/\(e.id).md"))
        } catch {
            // Keep the text in memory, tell the person clearly, and try again shortly.
            if failingSince == nil { failingSince = Date() }
            status = "NOT SAVED: \(error.localizedDescription)"
            let now = Date()
            if lastAlert == nil || now.timeIntervalSince(lastAlert ?? now) > 120 {
                lastAlert = now
                saveError = "My Diary could not write to \(entriesDir.path).\n\n\(error.localizedDescription)\n\nYour text is still in the window. Keep the app open; it will keep trying every 30 seconds. Check the diary folder in Settings."
            }
            pending[e.id]?.cancel()
            pending[e.id] = nil
            scheduleSave(e.id, delay: 30)
        }
    }

    // MARK: Google Drive copy

    /// Copies one file from the local folder to the Google Drive folder.
    @discardableResult
    private func mirror(relative: String) -> Bool {
        guard let drive = driveFolder else { return true }
        guard driveAvailable else {
            status = "Saved on this Mac \(timeString()). Google Drive is not available right now."
            needsDriveSync = true
            return false
        }
        let src = localFolder.appendingPathComponent(relative)
        let dst = drive.appendingPathComponent(relative)
        let backups = localFolder.appendingPathComponent("Backups")
        driveQueue.async { [weak self] in
            guard let self = self else { return }
            let problem = self.pushFile(relative: relative, src: src, dst: dst, backups: backups)
            DispatchQueue.main.async {
                if let problem = problem {
                    self.status = "Saved on this Mac. Google Drive copy failed: \(problem)"
                    self.needsDriveSync = true
                } else if self.needsDriveSync {
                    self.needsDriveSync = false
                    self.syncAll()
                }
            }
        }
        return true
    }

    /// Runs on driveQueue. Returns nil on success or a short description of the problem.
    private func pushFile(relative: String, src: URL, dst: URL, backups: URL) -> String? {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try Data(contentsOf: src)
            // If the Drive copy is no longer what this app put there, another device
            // changed it: keep that version in Backups before replacing it.
            if relative.hasSuffix(".md"), let known = lastPushed[relative],
               let remote = try? Data(contentsOf: dst), !remote.isEmpty,
               remote.hashValue != known, remote != data {
                DiaryStore.writeBackup(data: remote, name: dst.lastPathComponent, dir: backups)
            }
            try data.write(to: dst, options: .atomic)
            if let attrs = try? fm.attributesOfItem(atPath: src.path), let m = attrs[.modificationDate] as? Date {
                try? fm.setAttributes([.modificationDate: m], ofItemAtPath: dst.path)
            }
            lastPushed[relative] = data.hashValue
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private static func writeBackup(data: Data, name: String, dir: URL) {
        let fm = FileManager.default
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        let ns = name as NSString
        let stem = ns.deletingPathExtension
        let ext = ns.pathExtension.isEmpty ? "md" : ns.pathExtension
        let dst = dir.appendingPathComponent("\(stem).\(f.string(from: Date())).\(ext)")
        var out = data
        if let k = Vault.key, !Vault.isEncrypted(data),
           let sealed = try? Vault.seal(data, with: k, name: dst.lastPathComponent) {
            out = sealed
        }
        try? out.write(to: dst, options: .atomic)
    }

    /// True when the Google Drive folder's parent exists, i.e. the Drive app is running
    /// and signed in. Without this check the app would create an ordinary folder where
    /// Google Drive normally appears, and writing would silently go nowhere.
    private var driveAvailable: Bool {
        guard let drive = driveFolder else { return false }
        var isDir: ObjCBool = false
        let parent = drive.deletingLastPathComponent().path
        return FileManager.default.fileExists(atPath: parent, isDirectory: &isDir) && isDir.boolValue
    }

    /// Copies a file completely or not at all (atomic), and keeps its modification time,
    /// so a half-written copy can never later be mistaken for the newer version.
    private func copyFile(from src: URL, to dst: URL) -> Bool {
        do {
            let fm = FileManager.default
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try Data(contentsOf: src)
            try data.write(to: dst, options: .atomic)
            let m = modDate(src)
            if m != Date.distantPast {
                try? fm.setAttributes([.modificationDate: m], ofItemAtPath: dst.path)
            }
            return true
        } catch {
            status = "Copy failed: \(error.localizedDescription)"
            return false
        }
    }

    /// Removes backup copies older than 90 days so the Backups folder stays small.
    private func pruneBackups() {
        let fm = FileManager.default
        let dir = localFolder.appendingPathComponent("Backups")
        guard let names = try? fm.contentsOfDirectory(atPath: dir.path) else { return }
        let cutoff = Date().addingTimeInterval(-90 * 24 * 3600)
        for n in names where !n.hasPrefix(".") {
            let path = dir.appendingPathComponent(n).path
            guard let attrs = try? fm.attributesOfItem(atPath: path),
                  let m = attrs[.modificationDate] as? Date else { continue }
            if m < cutoff { try? fm.removeItem(atPath: path) }
        }
    }

    /// Keeps a copy of a version that is about to be replaced.
    private func backup(_ url: URL) {
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return }
        DiaryStore.writeBackup(data: data, name: url.lastPathComponent, dir: localFolder.appendingPathComponent("Backups"))
    }

    /// Moves a file to the Trash locally and removes its copy from Google Drive.
    private func remove(relative: String) {
        let fm = FileManager.default
        let local = localFolder.appendingPathComponent(relative)
        let existed = fm.fileExists(atPath: local.path)
        if existed {
            do {
                try fm.trashItem(at: local, resultingItemURL: nil)
            } catch {
                // The Trash is not available here: park the file in a "Deleted" folder
                // inside the diary instead of erasing it.
                let dir = localFolder.appendingPathComponent("Deleted")
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                let dst = dir.appendingPathComponent("\(Int(Date().timeIntervalSince1970))_\(local.lastPathComponent)")
                do {
                    try fm.moveItem(at: local, to: dst)
                } catch {
                    status = "Could not remove \(local.lastPathComponent)"
                }
            }
        }
        guard let drive = driveFolder else { return }
        let remote = drive.appendingPathComponent(relative)
        if driveAvailable {
            removeRemote(remote)
            if fm.fileExists(atPath: remote.path) { tombstones.insert(relative) }
        } else if existed {
            tombstones.insert(relative)
        }
        saveTombstones()
    }

    private func removeRemote(_ remote: URL) {
        let fm = FileManager.default
        guard fm.fileExists(atPath: remote.path) else { return }
        do {
            try fm.trashItem(at: remote, resultingItemURL: nil)
        } catch {
            try? fm.removeItem(at: remote)
        }
    }

    private func saveTombstones() {
        UserDefaults.standard.set(Array(tombstones), forKey: "deletedPaths")
    }

    private func fileNames(in dir: URL) -> Set<String> {
        let fm = FileManager.default
        let names = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
        return Set(names.filter { n in
            if n.hasPrefix(".") { return false }
            let attrs = try? fm.attributesOfItem(atPath: dir.appendingPathComponent(n).path)
            return (attrs?[.type] as? FileAttributeType) == FileAttributeType.typeRegular
        })
    }

    private func fileHead(_ url: URL) -> Data {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return Data() }
        defer { try? handle.close() }
        return handle.readData(ofLength: Vault.magic.count)
    }

    /// Reads only the first bytes of a file to see whether it is encrypted.
    private func isEncryptedFile(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        let head = handle.readData(ofLength: Vault.magic.count + 1)
        return Vault.isEncrypted(head)
    }

    private func sameSizeAndDate(_ a: URL, _ b: URL) -> Bool {
        let fm = FileManager.default
        guard let x = try? fm.attributesOfItem(atPath: a.path),
              let y = try? fm.attributesOfItem(atPath: b.path),
              let sx = x[.size] as? NSNumber, let sy = y[.size] as? NSNumber,
              let dx = x[.modificationDate] as? Date, let dy = y[.modificationDate] as? Date else {
            return false
        }
        return sx.int64Value == sy.int64Value && abs(dx.timeIntervalSince(dy)) < 2
    }

    private func modDate(_ url: URL) -> Date {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        return (attrs?[.modificationDate] as? Date) ?? Date.distantPast
    }

    /// Two-way sync between the local folder and the Google Drive folder.
    /// Missing files are copied in both directions; for entries that differ, the newer one wins.
    func syncAll() {
        guard let drive = driveFolder else {
            status = "Google Drive folder is not set (see Settings)"
            return
        }
        guard lockState == "unlocked" else { return }
        flush()
        guard driveAvailable else {
            status = "Google Drive is not available. Open the Google Drive app and sign in."
            return
        }
        let fm = FileManager.default

        // The key file travels with the diary. Two different keys are never mixed.
        let remoteKey = drive.appendingPathComponent("diary.key")
        let localKF = Vault.readKeyFile(keyFileURL)
        let remoteKF = Vault.readKeyFile(remoteKey)
        if let l = localKF, let r = remoteKF {
            if l.id != r.id {
                status = "Not synced: Google Drive holds a diary with a different key"
                return
            }
            if l.wrapped != r.wrapped {
                // Same key id but a different key file. It is only taken from Drive when it
                // really protects this diary's key (a passphrase change made on another Mac);
                // anything else is treated as tampering and replaced with our own.
                let genuine = Vault.key.map { Vault.verify($0, keyFile: r) } ?? false
                if genuine && modDate(remoteKey) > modDate(keyFileURL) {
                    _ = copyFile(from: keyFileURL, to: localFolder.appendingPathComponent("diary.key.previous"))
                    _ = copyFile(from: remoteKey, to: keyFileURL)
                } else {
                    _ = copyFile(from: keyFileURL, to: remoteKey)
                }
            }
        } else if localKF != nil {
            try? fm.createDirectory(at: drive, withIntermediateDirectories: true)
            if !copyFile(from: keyFileURL, to: remoteKey) {
                status = "Not synced: could not put the key file on Google Drive"
                return
            }
        } else if remoteKF != nil {
            status = "Not synced: the diary in Google Drive is encrypted. Use the lock setup screen to open it."
            return
        }
        var pushed = 0
        var pulled = 0
        var failed = 0
        var refused = 0     // files on Drive that are not genuine parts of this encrypted diary
        let strictFormat = localKF.map { UserDefaults.standard.bool(forKey: "format2-" + $0.id) } ?? false

        for sub in ["Entries", "Photos", "Research/Entries", "Research/Photos"] {
            let l = localFolder.appendingPathComponent(sub)
            let r = drive.appendingPathComponent(sub)
            try? fm.createDirectory(at: l, withIntermediateDirectories: true)
            do {
                try fm.createDirectory(at: r, withIntermediateDirectories: true)
            } catch {
                status = "Cannot reach Google Drive folder: \(error.localizedDescription)"
                return
            }
            let lf = fileNames(in: l)
            let rf = fileNames(in: r)

            for n in lf {
                let s = l.appendingPathComponent(n)
                let d = r.appendingPathComponent(n)
                // The file exists here (again), so it is no longer "deleted".
                tombstones.remove(sub + "/" + n)
                if !rf.contains(n) {
                    if copyFile(from: s, to: d) { pushed += 1 } else { failed += 1 }
                } else if sub.hasSuffix("Photos") {
                    // Once encryption is on, replace a plain photo on Drive with the encrypted one.
                    // Also replace a Drive copy that is still in the older encrypted format.
                    if Vault.key != nil && isEncryptedFile(s) && fileHead(s) != fileHead(d) {
                        if copyFile(from: s, to: d) { pushed += 1 } else { failed += 1 }
                    }
                } else if sub.hasSuffix("Entries") {
                    // Fast path: same size and same date means nothing changed,
                    // so the files are not even opened.
                    if sameSizeAndDate(s, d) { continue }
                    // If either side cannot be read right now (for example a Drive file
                    // that is not downloaded while offline), leave both untouched.
                    guard let a = try? Data(contentsOf: s), let b = try? Data(contentsOf: d) else {
                        failed += 1
                        continue
                    }
                    if a == b {
                        // Same text, different dates: line the dates up so the next
                        // sync can skip this file without reading it.
                        try? fm.setAttributes([.modificationDate: modDate(s)], ofItemAtPath: d.path)
                    } else {
                        // The two copies differ. The newer one wins, but the other is
                        // always kept in the Backups folder first. An empty Drive copy
                        // never replaces real text.
                        // With encryption on, a Drive version is only accepted if it decrypts
                        // with this diary's key under this file's name.
                        // Once this diary uses the name-bound format, the older format is no
                        // longer accepted from Drive either.
                        let genuine = Vault.key == nil
                            || (Vault.isEncrypted(b) && !(strictFormat && Vault.isFormat1(b)) && Vault.readable(b, name: n) != nil)
                        let remoteNewer = modDate(d) > modDate(s) && !(b.isEmpty && !a.isEmpty)
                        if remoteNewer && !genuine { refused += 1 }
                        let driveWins = remoteNewer && genuine
                        if driveWins {
                            backup(s)
                            if copyFile(from: d, to: s) { pulled += 1 } else { failed += 1 }
                        } else {
                            backup(d)
                            if copyFile(from: s, to: d) { pushed += 1 } else { failed += 1 }
                        }
                    }
                }
            }
            for n in rf where !lf.contains(n) {
                let s = r.appendingPathComponent(n)
                let d = l.appendingPathComponent(n)
                let key = sub + "/" + n
                if tombstones.contains(key) {
                    // Deleted on this Mac earlier: finish removing the Drive copy
                    // instead of bringing the entry back.
                    removeRemote(s)
                    if !fm.fileExists(atPath: s.path) { tombstones.remove(key) }
                    continue
                }
                if Vault.key != nil {
                    // Do not import anything that is not encrypted with this diary's key:
                    // that stops fake or tampered entries arriving through Google Drive.
                    let attrs = try? fm.attributesOfItem(atPath: s.path)
                    let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
                    let limit: Int64 = sub.hasSuffix("Entries") ? 20_000_000 : 300_000_000
                    guard size <= limit, let data = try? Data(contentsOf: s),
                          Vault.isEncrypted(data), !(strictFormat && Vault.isFormat1(data)),
                          Vault.readable(data, name: n) != nil else {
                        refused += 1
                        continue
                    }
                }
                if copyFile(from: s, to: d) {
                    pulled += 1
                    if Vault.key != nil { _ = encryptFile(d) }
                } else {
                    failed += 1
                }
            }
        }
        saveTombstones()

        if pulled > 0 { load() }
        if refused > 0 {
            status = "Synced, but \(refused) file(s) on Google Drive were refused: not encrypted with this diary's key"
        } else if failed > 0 {
            status = "Sync finished with \(failed) problem(s)"
        } else {
            status = "Synced with Google Drive \(timeString()) (sent \(pushed), received \(pulled))"
        }
    }

    // MARK: Folder settings

    func setLocalFolder(_ url: URL) {
        flush()
        for item in pending.values { item.cancel() }
        pending.removeAll()
        dirtySince.removeAll()
        unsaved.removeAll()
        entries = []
        selection = nil
        reindex()
        Thumbs.cache.removeAllObjects()
        localFolder = url
        UserDefaults.standard.set(url.path, forKey: DiaryStore.localKey)
        promptOnAppear = true
        enterFolder()    // a different folder may be locked with a different key, or not at all
    }

    func setDriveFolder(_ url: URL?) {
        driveFolder = url
        if let url = url {
            UserDefaults.standard.set(url.path, forKey: DiaryStore.driveKey)
            syncAll()
        } else {
            UserDefaults.standard.removeObject(forKey: DiaryStore.driveKey)
            status = "Google Drive sync turned off"
        }
    }

    /// Looks for the folder that the Google Drive app for Mac creates.
    static func detectGoogleDrive() -> URL? {
        let fm = FileManager.default
        let cloud = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Library")
            .appendingPathComponent("CloudStorage")
        guard let items = try? fm.contentsOfDirectory(at: cloud, includingPropertiesForKeys: nil) else { return nil }
        guard let account = items.first(where: { $0.lastPathComponent.hasPrefix("GoogleDrive") }) else { return nil }
        let myDrive = account.appendingPathComponent("My Drive")
        if fm.fileExists(atPath: myDrive.path) {
            return myDrive.appendingPathComponent("Diary")
        }
        return account.appendingPathComponent("Diary")
    }
}

// MARK: - Shared date formatters (creating one is slow, so each is made once)

enum Fmt {
    private static var cache: [String: DateFormatter] = [:]

    static func get(_ format: String) -> DateFormatter {
        if let f = cache[format] { return f }
        let f = DateFormatter()
        f.dateFormat = format
        cache[format] = f
        return f
    }

    static let time: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        return f
    }()
}

// MARK: - Photo thumbnails

enum Thumbs {
    static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 60
        return c
    }()

    static func image(for url: URL) -> NSImage? {
        let key = url.path as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 480
        ]
        guard let stored = try? Data(contentsOf: url),
              let plain = Vault.readable(stored, name: url.lastPathComponent),
              let source = CGImageSourceCreateWithData(plain as CFData, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let image = NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        cache.setObject(image, forKey: key)
        return image
    }
}
