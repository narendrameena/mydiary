import SwiftUI
import AppKit
import UniformTypeIdentifiers
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Theme (warm paper, soft ink, one quiet accent; follows light/dark mode)

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

struct Palette {
    let name: String
    let isDark: Bool
    let paper: UInt32
    let sidebar: UInt32
    let ink: UInt32
    let faint: UInt32
    let hairline: UInt32
    let row: UInt32
    let accent: UInt32
}

enum Theme {
    static let systemName = "System"

    static let palettes: [Palette] = [
        Palette(name: "Paper", isDark: false, paper: 0xFBF8F1, sidebar: 0xF3EEE3, ink: 0x2E2A25, faint: 0x8C8478, hairline: 0xE4DDCF, row: 0xE9E1D1, accent: 0xB5673F),
        Palette(name: "Sepia", isDark: false, paper: 0xF4ECD8, sidebar: 0xEBE0C8, ink: 0x4A3B2A, faint: 0x9A8770, hairline: 0xDDD0B4, row: 0xE2D5B8, accent: 0xA0522D),
        Palette(name: "Sage", isDark: false, paper: 0xF1F4EC, sidebar: 0xE6EBDD, ink: 0x2B332A, faint: 0x7C8876, hairline: 0xD6DDCB, row: 0xDAE2CF, accent: 0x5E7F5A),
        Palette(name: "Mist", isDark: false, paper: 0xF4F6F8, sidebar: 0xE9EDF1, ink: 0x27303A, faint: 0x7D8894, hairline: 0xD9DFE6, row: 0xDDE4EB, accent: 0x4A6FA5),
        Palette(name: "Rose", isDark: false, paper: 0xFBF3F1, sidebar: 0xF4E8E5, ink: 0x3A2A2A, faint: 0x9A8280, hairline: 0xE8D8D4, row: 0xEDDCD8, accent: 0xB5566A),
        Palette(name: "Ember", isDark: true, paper: 0x1E1C19, sidebar: 0x181614, ink: 0xE8E1D5, faint: 0x8E877B, hairline: 0x2E2B27, row: 0x2A2723, accent: 0xD9916A),
        Palette(name: "Midnight", isDark: true, paper: 0x141A24, sidebar: 0x0F141C, ink: 0xDCE3EE, faint: 0x7F8B9C, hairline: 0x232C3A, row: 0x1E2735, accent: 0x7FA7E0),
        Palette(name: "Forest", isDark: true, paper: 0x161D19, sidebar: 0x111714, ink: 0xDDE6DD, faint: 0x7E8C80, hairline: 0x24302A, row: 0x1F2A24, accent: 0x8FBF8A),
        Palette(name: "Plum", isDark: true, paper: 0x1D1820, sidebar: 0x17131A, ink: 0xE6DEEA, faint: 0x8D8294, hairline: 0x2D2632, row: 0x29222E, accent: 0xC79AD6),
        Palette(name: "Black", isDark: true, paper: 0x0E0E0E, sidebar: 0x090909, ink: 0xD8D8D8, faint: 0x777777, hairline: 0x1F1F1F, row: 0x1A1A1A, accent: 0xC9A26B)
    ]

    static var names: [String] { [systemName] + palettes.map { $0.name } }

    /// Name of the chosen theme. "System" follows the Mac's light/dark setting.
    static var currentName: String = UserDefaults.standard.string(forKey: "theme") ?? systemName {
        didSet { colors = makeColors() }
    }

    /// Colours of the current theme, built once per theme change.
    static var colors: [Color] = makeColors()

    static func nsDyn(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        }
    }

    static var nsInk: NSColor { palette.map { NSColor(hex: $0.ink) } ?? nsDyn(0x2E2A25, 0xE8E1D5) }
    static var nsAccent: NSColor { palette.map { NSColor(hex: $0.accent) } ?? nsDyn(0xB5673F, 0xD9916A) }

    static func makeColors() -> [Color] {
        if let p = palette {
            return [fixed(p.paper), fixed(p.sidebar), fixed(p.ink), fixed(p.faint), fixed(p.hairline), fixed(p.row), fixed(p.accent)]
        }
        return [dyn(0xFBF8F1, 0x1E1C19), dyn(0xF3EEE3, 0x181614), dyn(0x2E2A25, 0xE8E1D5), dyn(0x8C8478, 0x8E877B),
                dyn(0xE4DDCF, 0x2E2B27), dyn(0xE9E1D1, 0x2A2723), dyn(0xB5673F, 0xD9916A)]
    }

    static var palette: Palette? { palettes.first(where: { $0.name == currentName }) }

    static var scheme: ColorScheme? {
        guard let p = palette else { return nil }
        return p.isDark ? .dark : .light
    }

    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        let ns = NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        }
        return Color(nsColor: ns)
    }

    static func fixed(_ hex: UInt32) -> Color { Color(nsColor: NSColor(hex: hex)) }

    static var paper: Color { colors[0] }
    static var sidebar: Color { colors[1] }
    static var ink: Color { colors[2] }
    static var faint: Color { colors[3] }
    static var hairline: Color { colors[4] }
    static var rowSelected: Color { colors[5] }
    static var accent: Color { colors[6] }

    /// Width of the writing column: about 66 characters per line at the body size.
    static let columnWidth: CGFloat = 660
    static let bodySize: CGFloat = 19

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Font.system(size: size, weight: weight, design: .serif)
    }

    static func label(_ size: CGFloat = 10.5) -> Font {
        Font.system(size: size, weight: .semibold)
    }
}

// MARK: - Liquid Glass surfaces (macOS 26 and newer; a soft material on older systems)

extension View {
    @ViewBuilder
    func glassPanel(cornerRadius: CGFloat) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            self.background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(.ultraThinMaterial)
            )
        }
    }

    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(Capsule().fill(.ultraThinMaterial))
        }
    }
}

/// The window background: the theme's paper colour with two soft washes of the accent
/// colour, so the glass surfaces have something gentle to pick up.
struct PaperBackground: View {
    var body: some View {
        ZStack {
            Theme.paper
            RadialGradient(
                colors: [Theme.accent.opacity(0.22), Theme.accent.opacity(0.0)],
                center: .topLeading, startRadius: 0, endRadius: 620
            )
            RadialGradient(
                colors: [Theme.accent.opacity(0.12), Theme.accent.opacity(0.0)],
                center: .bottomTrailing, startRadius: 0, endRadius: 700
            )
        }
    }
}

// MARK: - Gentle prompts shown on an empty page

enum Prompts {
    static let all: [String] = [
        "What stayed with you today?",
        "What are you feeling right now, and where do you feel it?",
        "One small thing that went well today…",
        "What is on your mind that you have not said out loud?",
        "What surprised you today?",
        "Who did you think about today, and why?",
        "What would you like to remember about today?",
        "What felt heavy today? What felt light?",
        "What are you looking forward to?",
        "What did you learn about yourself this week?",
        "Describe one moment from today in detail.",
        "What do you need more of? Less of?",
        "What are you grateful for right now?",
        "What would make tomorrow a good day?",
        "Start anywhere. Just one sentence."
    ]

    static let research: [String] = [
        "What question are you trying to answer right now?",
        "What did you try today, and what happened?",
        "What surprised you in today's results?",
        "What did you read today, and what is the one idea worth keeping?",
        "What is not working, and what is your best guess why?",
        "What is the smallest next experiment?",
        "What would change your mind about your current hypothesis?",
        "Explain today's progress as if to a friend outside your field.",
        "What did you decide today, and why?",
        "What should future-you know before picking this up again?"
    ]

    static func prompt(for date: Date, journal: String) -> String {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let list = journal == "Research" ? research : all
        return list[day % list.count]
    }
}

// MARK: - Main window

struct ContentView: View {
    @EnvironmentObject var store: DiaryStore
    @EnvironmentObject var ui: UIState

    private var filtered: [Entry] {
        let cal = Calendar.current
        let query = ui.search.trimmingCharacters(in: .whitespaces)
        if query.isEmpty && ui.tagFilter.isEmpty && ui.dayFilter == nil { return store.entries }
        return store.entries.filter { e in
            if let day = ui.dayFilter, !cal.isDate(e.date, inSameDayAs: day) { return false }
            if !ui.tagFilter.isEmpty && !e.tags.contains(ui.tagFilter) { return false }
            if !query.isEmpty {
                let inText = e.text.localizedCaseInsensitiveContains(query)
                let inTags = e.tags.contains { $0.localizedCaseInsensitiveContains(query) }
                if !inText && !inTags { return false }
            }
            return true
        }
    }

    private var mainView: some View {
        HStack(spacing: 0) {
            if ui.showSidebar {
                Sidebar(entries: filtered, marked: store.markedDays)
                    .id(ui.theme)
                    .opacity(ui.chromeDim ? 0.35 : 1.0)
                    .padding(.leading, 10)
                    .padding(.bottom, 10)
                    // In a normal window the close / minimise / zoom buttons sit at the
                    // top left, so the panel starts below them. In full screen they are
                    // hidden and the panel can use the whole height.
                    .padding(.top, ui.isFullScreen ? 10 : 38)
            }
            detail
        }
    }

    var body: some View {
        Group {
            if store.lockState == "unlocked" {
                mainView
            } else {
                LockScreen()
                    .id(store.lockState + ui.theme)
            }
        }
        .background(PaperBackground().id(ui.theme))
        .ignoresSafeArea()
        .preferredColorScheme(Theme.scheme)
        .confirmationDialog("Delete this entry?", isPresented: $ui.confirmDelete) {
            Button("Move to Trash", role: .destructive) {
                if let id = ui.deleteTarget { store.delete(id) }
                ui.deleteTarget = nil
            }
            Button("Cancel", role: .cancel) {
                ui.deleteTarget = nil
            }
        } message: {
            Text("The entry and its photos are moved to the Trash on this Mac and removed from Google Drive.")
        }
        .alert("My Diary", isPresented: Binding<Bool>(
            get: { store.saveError != nil },
            set: { shown in if !shown { store.saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.saveError ?? "")
        }
        .animation(.easeInOut(duration: 0.25), value: ui.showSidebar)
        .animation(.easeInOut(duration: 0.7), value: ui.chromeDim)
    }

    private var detail: some View {
        ZStack(alignment: .topTrailing) {
            if let id = store.selection, store.entries.contains(where: { $0.id == id }) {
                EntryEditor(entryBinding: store.binding(for: id))
                    .id(id + "|" + ui.theme)
            } else {
                VStack(spacing: 16) {
                    Text("A quiet place to write")
                        .font(Theme.serif(26))
                        .foregroundStyle(Theme.ink)
                    Button("Begin today's page") { store.openToday() }
                        .keyboardShortcut(.defaultAction)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: 16) {
                Button {
                    ui.showSidebar.toggle()
                } label: {
                    Image(systemName: "sidebar.left")
                }
                .help("Show or hide the sidebar (⌃⌘S)")

                if store.encryptionOn {
                    Button {
                        store.lock()
                    } label: {
                        Image(systemName: "lock")
                    }
                    .help("Lock My Diary (⌘L)")
                }

                Button {
                    ui.showThemes = true
                } label: {
                    Image(systemName: "paintpalette")
                }
                .help("Colour theme")
                .popover(isPresented: $ui.showThemes, arrowEdge: .bottom) {
                    themePicker
                }

                Button {
                    store.newEntry(on: ui.dayFilter)
                } label: {
                    Image(systemName: "plus")
                }
                .help("New entry (⌘N)")
            }
            .buttonStyle(.plain)
            .font(.system(size: 14))
            .foregroundStyle(Theme.ink.opacity(0.7))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassCapsule()
            .padding(.top, 12)
            .padding(.trailing, 16)
            .opacity(ui.chromeDim ? 0.15 : 1.0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension ContentView {
    /// Grid of colour themes, each shown as a small preview of the page.
    var themePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Colour theme")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(96), spacing: 10), count: 3), spacing: 10) {
                themeSwatch(name: Theme.systemName, paper: Theme.dyn(0xFBF8F1, 0x1E1C19), ink: Theme.dyn(0x2E2A25, 0xE8E1D5), accent: Theme.dyn(0xB5673F, 0xD9916A))
                ForEach(Theme.palettes, id: \.name) { p in
                    themeSwatch(name: p.name, paper: Theme.fixed(p.paper), ink: Theme.fixed(p.ink), accent: Theme.fixed(p.accent))
                }
            }
        }
        .padding(16)
        .background(Theme.paper)
        .preferredColorScheme(Theme.scheme)
    }

    func themeSwatch(name: String, paper: Color, ink: Color, accent: Color) -> some View {
        let active = ui.theme == name
        return Button {
            ui.theme = name
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(paper)
                    RoundedRectangle(cornerRadius: 9)
                        .stroke(active ? accent : Color.gray.opacity(0.35), lineWidth: active ? 2.5 : 1)
                    HStack(spacing: 6) {
                        Text("Aa")
                            .font(Font.system(size: 19, weight: .medium, design: .serif))
                            .foregroundStyle(ink)
                        Circle()
                            .fill(accent)
                            .frame(width: 8, height: 8)
                    }
                }
                .frame(width: 96, height: 54)
                Text(name)
                    .font(.system(size: 11, weight: active ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Lock screen and first-time setup

struct LockScreen: View {
    @EnvironmentObject var store: DiaryStore
    @EnvironmentObject var ui: UIState

    var body: some View {
        VStack(spacing: 16) {
            if store.lockState == "setup" {
                Image(systemName: "lock.shield")
                    .font(.system(size: 34))
                    .foregroundStyle(Theme.accent)
            }

            if store.lockState == "setup" {
                setup
            } else {
                locked
            }

            if !store.lockMessage.isEmpty {
                Text(store.lockMessage)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: 400)
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            if store.lockState == "locked" && !ui.showPassField {
                store.unlockWithTouchID()
            }
        }
    }

    private var locked: some View {
        VStack(spacing: 14) {
            Text("My Diary is locked")
                .font(Theme.serif(26, .medium))
                .foregroundStyle(Theme.ink)

            Button {
                store.unlockWithTouchID()
            } label: {
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: 92, height: 92)
                        Image(systemName: "touchid")
                            .font(.system(size: 46, weight: .regular))
                            .foregroundStyle(Theme.paper)
                    }
                    Text("Unlock with fingerprint")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Text("Click anywhere or press Return")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
            .padding(.vertical, 6)

            if ui.showPassField {
                HStack(spacing: 8) {
                    SecureField("Passphrase", text: $ui.pass1)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 230)
                        .onSubmit { tryPassphrase() }
                    Button("Unlock") { tryPassphrase() }
                }
            } else {
                Button("Use passphrase instead") {
                    ui.showPassField = true
                }
                .buttonStyle(.link)
                .font(.system(size: 11.5))
            }
        }
        .onAppear {
            // Ask for the fingerprint straight away, without waiting for a click.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                if store.lockState == "locked" && store.promptOnAppear && NSApp.isActive {
                    store.promptOnAppear = false
                    store.unlockWithTouchID()
                }
            }
        }
    }

    private func tryPassphrase() {
        let p = ui.pass1
        ui.pass1 = ""
        if p.isEmpty { return }
        store.unlock(passphrase: p)
    }

    private var setup: some View {
        VStack(spacing: 12) {
            Text("Keep your diary private")
                .font(Theme.serif(26, .medium))
                .foregroundStyle(Theme.ink)

            Text("Touch ID or your Mac password will open the diary on this Mac, and every entry and photo is encrypted on disk and in Google Drive.\n\nChoose a passphrase. It is the only way to open the diary on another Mac. If you forget it and also lose this Mac, the diary cannot be recovered by anyone.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.faint)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            SecureField("Passphrase (at least 8 characters)", text: $ui.pass1)
                .textFieldStyle(.roundedBorder)
                .frame(width: 300)
            SecureField("Type it again", text: $ui.pass2)
                .textFieldStyle(.roundedBorder)
                .frame(width: 300)
                .onSubmit { turnOn() }

            Button("Turn On Lock and Encryption") { turnOn() }
                .controlSize(.large)

            HStack(spacing: 18) {
                Button("Not now") {
                    ui.pass1 = ""
                    ui.pass2 = ""
                    store.skipSetup()
                }
                Button("I already have an encrypted diary in Google Drive") {
                    ui.pass1 = ""
                    ui.pass2 = ""
                    store.restoreFromDrive()
                }
            }
            .buttonStyle(.link)
            .font(.system(size: 12))

            Text("Before encrypting, a plain copy of your current entries is saved next to the diary folder as “Diary safety copy (NOT encrypted)”. Delete it once you have checked that everything opens.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.faint)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func turnOn() {
        let a = ui.pass1
        let b = ui.pass2
        if a.count < 8 {
            store.lockMessage = "Use at least 8 characters."
            return
        }
        if a != b {
            store.lockMessage = "The two passphrases are not the same."
            return
        }
        ui.pass1 = ""
        ui.pass2 = ""
        store.setUp(passphrase: a)
    }
}

// MARK: - Sidebar

struct Sidebar: View {
    @EnvironmentObject var store: DiaryStore
    @EnvironmentObject var ui: UIState
    let entries: [Entry]
    let marked: Set<DateComponents>

    private var streakText: String {
        let n = store.streak
        if n <= 0 { return "A fresh page is waiting" }
        if n == 1 { return "1 day of writing" }
        return "\(n) days in a row"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 20)

            VStack(alignment: .leading, spacing: 3) {
                Text(store.journal)
                    .font(Theme.serif(24, .medium))
                    .foregroundStyle(Theme.ink)
                Text(streakText)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.faint)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 12)

            journalSwitch
                .padding(.horizontal, 14)
                .padding(.bottom, 14)

            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.faint)
                TextField("Search", text: $ui.search)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(Theme.rowSelected.opacity(0.7)))
            .padding(.horizontal, 14)
            .padding(.bottom, 14)

            MonthGrid(marked: marked)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)

            if !store.allTags.isEmpty || ui.dayFilter != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if ui.dayFilter != nil || !ui.tagFilter.isEmpty {
                            chip("All", active: false) {
                                ui.dayFilter = nil
                                ui.tagFilter = ""
                            }
                        }
                        ForEach(store.allTags, id: \.self) { t in
                            chip("#" + t, active: ui.tagFilter == t) {
                                ui.tagFilter = (ui.tagFilter == t) ? "" : t
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.bottom, 10)
            }

            Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(entries) { e in
                        EntryRow(entry: e, selected: store.selection == e.id)
                            .onTapGesture {
                                store.selection = e.id
                            }
                            .contextMenu {
                                Button("Delete Entry…") {
                                    ui.deleteTarget = e.id
                                    ui.confirmDelete = true
                                }
                            }
                    }
                    if entries.isEmpty {
                        Text(store.entries.isEmpty ? "Nothing written yet" : "No entries match")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.faint)
                            .padding(12)
                    }
                }
                .padding(8)
            }
        }
        .frame(width: 276)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .glassPanel(cornerRadius: 22)
    }

    /// Pill switch between the two journals.
    private var journalSwitch: some View {
        HStack(spacing: 0) {
            ForEach(DiaryStore.journals, id: \.self) { name in
                let active = store.journal == name
                Button {
                    store.switchJournal(name)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: name == "Research" ? "flask" : "heart")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(name)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(active ? Theme.paper : Theme.faint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        Capsule().fill(active ? Theme.accent : Color.clear)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help("Open the \(name) journal")
            }
        }
        .padding(3)
        .background(Capsule().fill(Theme.rowSelected))
        .animation(.easeInOut(duration: 0.2), value: store.journal)
    }

    private func chip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(active ? Theme.paper : Theme.faint)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(active ? Theme.accent : Theme.rowSelected))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Calendar

struct MonthGrid: View {
    @EnvironmentObject var ui: UIState
    let marked: Set<DateComponents>

    private let cal = Calendar.current

    private var title: String {
        return Fmt.get("MMMM yyyy").string(from: ui.month)
    }

    private var weekdaySymbols: [String] {
        let symbols = cal.veryShortWeekdaySymbols
        let shift = cal.firstWeekday - 1
        return Array(symbols[shift...]) + Array(symbols[..<shift])
    }

    private var days: [Date?] {
        guard let interval = cal.dateInterval(of: .month, for: ui.month),
              let count = cal.range(of: .day, in: .month, for: ui.month)?.count else { return [] }
        let first = interval.start
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        var out: [Date?] = Array(repeating: nil, count: lead)
        for d in 0..<count {
            out.append(cal.date(byAdding: .day, value: d, to: first))
        }
        return out
    }

    private func shift(_ by: Int) {
        if let m = cal.date(byAdding: .month, value: by, to: ui.month) { ui.month = m }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text(title.uppercased())
                    .font(Theme.label())
                    .tracking(1.4)
                    .foregroundStyle(Theme.faint)
                Spacer()
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Button {
                    ui.month = Date()
                    ui.dayFilter = nil
                } label: {
                    Image(systemName: "circle.fill").font(.system(size: 5))
                }
                .help("Back to this month")
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
            }
            .buttonStyle(.plain)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.faint)
            .padding(.horizontal, 4)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(weekdaySymbols[i])
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(Theme.faint.opacity(0.7))
                }
                ForEach(Array(days.enumerated()), id: \.offset) { item in
                    if let day = item.element {
                        dayCell(day)
                    } else {
                        Color.clear.frame(height: 28)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let comps = cal.dateComponents([.year, .month, .day], from: day)
        let hasEntry = marked.contains(comps)
        let isToday = cal.isDateInToday(day)
        var isSelected = false
        if let sel = ui.dayFilter { isSelected = cal.isDate(sel, inSameDayAs: day) }

        return Button {
            ui.dayFilter = isSelected ? nil : day
        } label: {
            VStack(spacing: 2) {
                Text("\(comps.day ?? 0)")
                    .font(.system(size: 11.5, weight: isToday ? .bold : .regular))
                    .foregroundStyle(isToday ? Theme.accent : (hasEntry ? Theme.ink : Theme.faint))
                Circle()
                    .fill(hasEntry ? Theme.accent : Color.clear)
                    .frame(width: 3.5, height: 3.5)
            }
            .frame(maxWidth: .infinity, minHeight: 28)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(isSelected ? Theme.rowSelected : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Entry list row

struct EntryRow: View {
    let entry: Entry
    let selected: Bool

    private var dayString: String {
        let cal = Calendar.current
        let sameYear = cal.component(.year, from: entry.date) == cal.component(.year, from: Date())
        return Fmt.get(sameYear ? "EEE d MMM" : "EEE d MMM yyyy").string(from: entry.date).uppercased()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(dayString)
                    .font(Theme.label(9.5))
                    .tracking(1.2)
                    .foregroundStyle(selected ? Theme.accent : Theme.faint)
                if !entry.mood.isEmpty {
                    Text(entry.mood).font(.system(size: 10))
                }
                Spacer()
                if !entry.photos.isEmpty {
                    Image(systemName: "photo")
                        .font(.system(size: 9))
                        .foregroundStyle(Theme.faint)
                }
            }
            Text(entry.title)
                .font(Theme.serif(14.5, .medium))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            if !entry.preview.isEmpty {
                Text(entry.preview)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.faint)
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill(selected ? Theme.rowSelected : Color.clear)
        )
        .contentShape(Rectangle())
    }
}

// MARK: - Editor (the page)

struct EntryEditor: View {
    let entryBinding: Binding<Entry>
    @EnvironmentObject var store: DiaryStore
    @EnvironmentObject var ui: UIState

    private var entry: Entry { entryBinding.wrappedValue }

    private static let moods = ["🤩", "😀", "🙂", "😐", "😔", "😢", "😡", "😴", "🤒"]

    private var textBinding: Binding<String> {
        Binding<String>(
            get: { entryBinding.wrappedValue.text },
            set: { newValue in
                if newValue != entryBinding.wrappedValue.text {
                    entryBinding.wrappedValue.text = newValue
                    ui.noteTyping()
                }
            }
        )
    }

    private var tagBinding: Binding<String> {
        Binding<String>(
            get: { ui.tagText },
            set: { newValue in
                ui.tagText = newValue
                let parsed = EntryFile.list(newValue)
                if parsed != entryBinding.wrappedValue.tags {
                    entryBinding.wrappedValue.tags = parsed
                }
            }
        )
    }

    private var weekday: String {
        return Fmt.get("EEEE").string(from: entry.date).uppercased()
    }

    private var dateLine: String {
        return Fmt.get("d MMMM yyyy").string(from: entry.date)
    }

    private var timeLine: String {
        return Fmt.time.string(from: entry.date)
    }

    private var chromeOpacity: Double { ui.chromeDim ? 0.15 : 1.0 }

    private var statusIsWarning: Bool {
        let s = store.status
        for word in ["NOT", "Not ", "not ", "failed", "refused", "problem", "ould not", "Cannot"] {
            if s.contains(word) { return true }
        }
        return false
    }

    private var statusSymbol: String {
        let s = store.status
        if statusIsWarning { return "exclamationmark.triangle.fill" }
        if s.contains("Google Drive") { return "checkmark.icloud" }
        if s.hasPrefix("Saved") { return "checkmark.circle" }
        return "info.circle"
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.top, 56)
                    .padding(.bottom, 22)
                    .opacity(ui.chromeDim ? 0.35 : 1.0)

                ZStack(alignment: .topLeading) {
                    if entry.text.isEmpty {
                        Text(Prompts.prompt(for: entry.date, journal: store.journal))
                            .font(Theme.serif(Theme.bodySize))
                            .italic()
                            .foregroundStyle(Theme.faint.opacity(0.65))
                            .padding(.leading, ui.firstLineIndent ? 5 + PageTextView.indentWidth : 5)
                            .padding(.top, 2)
                            .allowsHitTesting(false)
                    }
                    PageTextView(
                        text: textBinding,
                        fontSize: Theme.bodySize,
                        ink: Theme.nsInk,
                        accent: Theme.nsAccent,
                        justified: ui.justified,
                        firstLineIndent: ui.firstLineIndent,
                        paragraphSpacing: CGFloat(ui.paragraphSpacing)
                    )
                    // Wider than the column by one gutter on each side, so the text keeps
                    // its position and the scroll bar sits outside it.
                    .padding(.horizontal, -PageTextView.gutter)
                }

                if !entry.photos.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(entry.photos, id: \.self) { name in
                                PhotoThumb(url: store.photoURL(name))
                                    .onTapGesture {
                                        store.openPhoto(name)
                                    }
                                    .contextMenu {
                                        Button("Open") {
                                            store.openPhoto(name)
                                        }
                                        Button("Remove Photo") {
                                            store.removePhoto(name, from: entry.id)
                                        }
                                    }
                            }
                        }
                        .padding(.vertical, 12)
                    }
                    .frame(height: 124)
                }

                if !ui.rewordState.isEmpty {
                    rewordCard
                        .padding(.top, 8)
                }

                footer
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .glassCapsule()
                    .padding(.top, 10)
                    .padding(.bottom, 14)
                    .opacity(chromeOpacity)
            }
            .frame(maxWidth: Theme.columnWidth)
            .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            ui.tagText = entry.tags.joined(separator: ", ")
            ui.showDatePicker = false
            ui.rewordState = ""
        }
        .onDisappear {
            store.flush()
        }
        .alert("Better wording", isPresented: Binding<Bool>(
            get: { ui.helpMessage != nil },
            set: { shown in if !shown { ui.helpMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(ui.helpMessage ?? "")
        }
    }

    private var header: some View {
        Button {
            ui.showDatePicker = true
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(weekday + "  ·  " + timeLine)
                    .font(Theme.label())
                    .tracking(1.8)
                    .foregroundStyle(Theme.accent)
                Text(dateLine)
                    .font(Theme.serif(30, .medium))
                    .foregroundStyle(Theme.ink)
            }
            .padding(.leading, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Change the date of this entry")
        .popover(isPresented: $ui.showDatePicker, arrowEdge: .bottom) {
            DatePicker("Date", selection: entryBinding.date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding(14)
        }
    }

    /// The bottom bar. In a narrow window it switches to a compact form (icons only)
    /// instead of squeezing or cutting off its labels.
    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            footerRow(compact: false)
            footerRow(compact: true)
        }
    }

    private func footerRow(compact: Bool) -> some View {
        HStack(spacing: compact ? 11 : 14) {
            Menu {
                ForEach(EntryEditor.moods, id: \.self) { m in
                    Button(m) { entryBinding.wrappedValue.mood = m }
                }
                Divider()
                Button("No mood") { entryBinding.wrappedValue.mood = "" }
            } label: {
                Text(entry.mood.isEmpty ? "Mood" : entry.mood)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            Image(systemName: "number")
                .font(.system(size: 10))
            TextField(compact ? "tags" : "tags, separated by commas", text: tagBinding)
                .textFieldStyle(.plain)
                .frame(minWidth: compact ? 40 : 150, maxWidth: 200)

            Spacer()

            if !store.status.isEmpty {
                // A small icon instead of cut-off text: tick = saved, cloud = also on
                // Google Drive, warning triangle = something needs attention.
                // Click it (or hover) to read the full message.
                Button {
                    ui.showStatus = true
                } label: {
                    Image(systemName: statusSymbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(statusIsWarning ? Color.orange : Theme.ink.opacity(0.65))
                }
                .buttonStyle(.plain)
                .help(store.status)
                .popover(isPresented: $ui.showStatus, arrowEdge: .top) {
                    Text(store.status)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 300, alignment: .leading)
                        .padding(14)
                        .background(Theme.paper)
                        .preferredColorScheme(Theme.scheme)
                }
            }
            Text(compact ? "\(entry.wordCount)" : "\(entry.wordCount) words")
                .fixedSize()
                .help("\(entry.wordCount) words")

            Button {
                ui.issues = WritingHelp.check()
                ui.showCheck = true
            } label: {
                Group {
                    if compact {
                        Image(systemName: "checkmark.circle")
                    } else {
                        Label("Check", systemImage: "checkmark.circle")
                    }
                }
                .fixedSize()
            }
            .buttonStyle(.plain)
            .help("Check spelling and grammar on this page")
            .popover(isPresented: $ui.showCheck, arrowEdge: .top) {
                checkPanel
            }

            Button {
                WritingHelp.startReword()
            } label: {
                Group {
                    if compact {
                        Image(systemName: "wand.and.stars")
                    } else {
                        Label("Reword", systemImage: "wand.and.stars")
                    }
                }
                .fixedSize()
            }
            .buttonStyle(.plain)
            .help("Better wording for the selected line or paragraph (⌘R)")

            Button {
                pickPhotos()
            } label: {
                Image(systemName: "photo")
            }
            .buttonStyle(.plain)
            .help("Add a photo")

            Menu {
                Menu("Page Style") {
                    Toggle("Justified Text", isOn: $ui.justified)
                    Toggle("Indent First Line of Paragraphs", isOn: $ui.firstLineIndent)
                    Picker("Space Between Paragraphs", selection: $ui.paragraphSpacing) {
                        Text("None").tag(0.0)
                        Text("Small").tag(8.0)
                        Text("Large").tag(16.0)
                    }
                }
                Divider()
                Button("Change Date…") { ui.showDatePicker = true }
                Button("Show File in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([store.entriesDir.appendingPathComponent(entry.id + ".md")])
                }
                Divider()
                Button("Delete Entry…") {
                    ui.deleteTarget = entry.id
                    ui.confirmDelete = true
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .font(.system(size: 11.5))
        .foregroundStyle(Theme.ink.opacity(0.65))
    }

    /// Quiet card with the suggested wording: Replace, Another, or dismiss.
    private var rewordCard: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(Theme.accent)
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 10) {
                if ui.rewordState == "working" {
                    Text("Finding better words…")
                        .font(Theme.serif(16))
                        .italic()
                        .foregroundStyle(Theme.faint)
                } else if ui.rewordState == "done" {
                    ScrollView {
                        Text(ui.rewordText)
                            .font(Theme.serif(17))
                            .lineSpacing(6)
                            .foregroundStyle(Theme.ink)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 190)
                    HStack(spacing: 18) {
                        Button("Replace") { WritingHelp.acceptReword() }
                            .foregroundStyle(Theme.accent)
                            .keyboardShortcut(.return, modifiers: .command)
                            .help("Use this wording (⌘↩). Undo with ⌘Z.")
                        Button("Another") { WritingHelp.startReword() }
                        Spacer()
                        Button {
                            ui.rewordState = ""
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .keyboardShortcut(.cancelAction)
                        .help("Keep my own words (Esc)")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                } else {
                    Text(ui.rewordState == "moved"
                         ? "The text changed in the meantime. Select it again and press Reword."
                         : "No suggestion this time. Try again, or select a shorter part.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.faint)
                    HStack(spacing: 18) {
                        Button("Try again") { WritingHelp.startReword() }
                            .foregroundStyle(Theme.accent)
                        Button("Apple Writing Tools") {
                            ui.rewordState = ""
                            ui.helpMessage = WritingHelp.reword()
                        }
                        Spacer()
                        Button {
                            ui.rewordState = ""
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .keyboardShortcut(.cancelAction)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                }
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel(cornerRadius: 16)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The list shown by the Check button: each problem with one-click fixes.
    private var checkPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(ui.issues.isEmpty ? "Nothing to fix. Nicely written." : (ui.issues.count == 1 ? "1 thing to polish" : "\(ui.issues.count) things to polish"))
                .font(.headline)
                .foregroundStyle(Theme.ink)

            if !ui.issues.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(ui.issues) { issue in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(issue.isSpelling ? "SPELLING" : "GRAMMAR")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .tracking(1.2)
                                    .foregroundStyle(issue.isSpelling ? Color.red : Color.green)
                                Button {
                                    WritingHelp.show(issue)
                                } label: {
                                    Text("“" + issue.fragment + "”")
                                        .font(Font.system(size: 15, design: .serif))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(3)
                                        .multilineTextAlignment(.leading)
                                }
                                .buttonStyle(.plain)
                                .help("Show this place in the text")
                                Text(issue.note)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(Theme.faint)
                                    .fixedSize(horizontal: false, vertical: true)
                                HStack(spacing: 6) {
                                    ForEach(issue.suggestions, id: \.self) { s in
                                        Button(s) {
                                            _ = WritingHelp.apply(issue, replacement: s)
                                            ui.issues = WritingHelp.check()
                                        }
                                        .controlSize(.small)
                                    }
                                    if issue.isSpelling {
                                        Button("It's correct") {
                                            WritingHelp.learn(issue)
                                            ui.issues = WritingHelp.check()
                                        }
                                        .controlSize(.small)
                                        .buttonStyle(.link)
                                        .help("Teach the Mac this word (a name or place)")
                                    }
                                }
                            }
                            Divider()
                        }
                    }
                }
                .frame(maxHeight: 340)
            }

            if !WritingHelp.tricky.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("WORDS TO PRACTISE")
                        .font(.system(size: 9.5, weight: .semibold))
                        .tracking(1.2)
                        .foregroundStyle(Theme.faint)
                    ForEach(WritingHelp.tricky, id: \.self) { line in
                        Text(line).font(.system(size: 12)).foregroundStyle(Theme.ink)
                    }
                }
            }

            Text("For better wording, select a line or paragraph and press Reword.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.faint)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 340)
        .background(Theme.paper)
        .preferredColorScheme(Theme.scheme)
    }

    private func pickPhotos() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [UTType.image]
        panel.prompt = "Add"
        if panel.runModal() == .OK {
            store.addPhotos(panel.urls, to: entry.id)
        }
    }
}

// MARK: - Writing help (all on this Mac: nothing is sent anywhere)

enum WritingHelp {
    static weak var textView: NSTextView?

    struct Issue: Identifiable {
        let id: Int
        let range: NSRange
        let fragment: String
        let isSpelling: Bool
        let note: String
        let suggestions: [String]
    }

    /// The dictionary language that matches the English style chosen in Settings.
    static var languageCode: String {
        UIState.shared.englishStyle == "american" ? "en_US" : "en_GB"
    }

    /// Makes spelling, grammar and automatic correction follow that variety of English
    /// (so "colour" and "realise" are right, and "color" is flagged, in British mode).
    static func applyLanguage() {
        let checker = NSSpellChecker.shared
        checker.automaticallyIdentifiesLanguages = false
        _ = checker.setLanguage(languageCode)
    }

    /// Checks the whole page for spelling and grammar and returns what it found.
    static func check() -> [Issue] {
        guard let tv = textView else { return [] }
        let text = tv.string
        let ns = text as NSString
        if ns.length == 0 { return [] }
        let checker = NSSpellChecker.shared
        let tag = tv.spellCheckerDocumentTag
        let types: NSTextCheckingResult.CheckingType = [.spelling, .grammar]
        let results = checker.check(
            text,
            range: NSRange(location: 0, length: ns.length),
            types: types.rawValue,
            options: [.orthography: NSOrthography.defaultOrthography(forLanguage: languageCode.replacingOccurrences(of: "_", with: "-"))],
            inSpellDocumentWithTag: tag,
            orthography: nil,
            wordCount: nil
        )

        var found: [(NSRange, Bool, String, [String])] = []
        for r in results {
            if r.resultType == .spelling {
                let guesses = checker.guesses(forWordRange: r.range, in: text, language: languageCode, inSpellDocumentWithTag: tag) ?? []
                found.append((r.range, true, "This word may be misspelled.", Array(guesses.prefix(4))))
            } else if r.resultType == .grammar {
                for detail in r.grammarDetails ?? [] {
                    guard let value = detail[NSGrammarRange] as? NSValue else { continue }
                    let rel = value.rangeValue
                    let abs = NSRange(location: r.range.location + rel.location, length: rel.length)
                    let note = (detail[NSGrammarUserDescription] as? String) ?? "This part may not be grammatical."
                    let fixes = (detail[NSGrammarCorrections] as? [String]) ?? []
                    found.append((abs, false, note, Array(fixes.prefix(4))))
                }
            }
        }

        var issues: [Issue] = []
        for item in found.sorted(by: { $0.0.location < $1.0.location }) {
            let range = item.0
            if range.length <= 0 || range.location < 0 || range.location + range.length > ns.length { continue }
            issues.append(Issue(
                id: issues.count,
                range: range,
                fragment: ns.substring(with: range),
                isSpelling: item.1,
                note: item.2,
                suggestions: item.3
            ))
        }
        return issues
    }

    /// Scrolls to the place in the text and flashes it.
    static func show(_ issue: Issue) {
        guard let tv = textView else { return }
        let length = (tv.string as NSString).length
        if issue.range.location + issue.range.length > length { return }
        tv.scrollRangeToVisible(issue.range)
        tv.showFindIndicator(for: issue.range)
    }

    /// Replaces the fragment with the chosen suggestion (can be undone with Cmd+Z).
    static func apply(_ issue: Issue, replacement: String) -> Bool {
        guard let tv = textView else { return false }
        let ns = tv.string as NSString
        if issue.range.location + issue.range.length > ns.length { return false }
        if ns.substring(with: issue.range) != issue.fragment { return false }
        tv.insertText(replacement, replacementRange: issue.range)
        if issue.isSpelling { rememberTricky(wrong: issue.fragment, right: replacement) }
        return true
    }

    /// Tells the Mac this word is correct (names, places) so it is not flagged again.
    static func learn(_ issue: Issue) {
        NSSpellChecker.shared.learnWord(issue.fragment)
    }

    /// Opens Apple's on-device Writing Tools for the selected text. If nothing is
    /// selected, the paragraph the cursor is in gets selected first.
    /// Returns a message when rewording is not available on this Mac.
    static func reword() -> String? {
        guard let tv = textView else { return "Click in the page first." }
        if (tv.string as NSString).length == 0 { return "Write something first, then ask for better wording." }
        tv.window?.makeFirstResponder(tv)
        if tv.selectedRange().length == 0 {
            tv.selectParagraph(nil)
        }
        if #available(macOS 15.2, *) {
            if NSApp.sendAction(#selector(NSResponder.showWritingTools(_:)), to: nil, from: nil) {
                return nil
            }
        }
        return "Better wording uses Apple Intelligence Writing Tools, which work on this Mac without sending your diary to another company.\n\nTo turn it on: System Settings → Apple Intelligence & Siri → turn on Apple Intelligence. It needs macOS 15.2 or newer and a Mac with Apple silicon.\n\nAfter that, select a line or paragraph and press Reword."
    }

    // Personal list of words that were corrected, to practise later.
    private static let trickyKey = "trickyWords"

    static var tricky: [String] {
        UserDefaults.standard.stringArray(forKey: trickyKey) ?? []
    }

    static func rememberTricky(wrong: String, right: String) {
        if wrong.lowercased() == right.lowercased() { return }   // only a capital letter changed
        let line = "\(wrong.lowercased()) → \(right.lowercased())"
        var list = tricky.filter { $0 != line }
        list.insert(line, at: 0)
        UserDefaults.standard.set(Array(list.prefix(8)), forKey: trickyKey)
    }
}

// MARK: - Rewording with the language model built into the Mac (runs on this Mac)

enum Rewriter {
    /// What the language model is told. The style comes from Settings; the default is
    /// refined, polite British English.
    static var instructions: String {
        let base = "You help someone improve their personal diary. English is their second language. "
        let rules = " Keep their meaning, their personal voice and feelings, the first person, and about the same length. Do not add facts, advice or comments. Reply with only the rewritten text, nothing else."
        switch UIState.shared.englishStyle {
        case "american":
            return base + "Rewrite the text they give you in clear, natural, correct American English, with American spelling." + rules
        case "british-plain":
            return base + "Rewrite the text they give you in clear, natural, correct British English. Always use British spelling (colour, realise, organise, travelled, centre, programme) and British vocabulary and punctuation." + rules
        default:
            return base + "Rewrite the text they give you in polished, refined and polite British English, the way a well-educated, well-mannered British person would write in a private journal. Always use British spelling (colour, realise, organise, travelled, centre, programme), British vocabulary and idiom (for example 'rather', 'quite', 'I should like', 'a great deal'), and a courteous, graceful, understated tone. Prefer elegant, precise words to blunt or slangy ones, but stay warm and sincere: never stiff, pompous or old-fashioned." + rules
        }
    }

    static var available: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability { return true }
        }
        #endif
        return false
    }

    static func rewrite(_ text: String, completion: @escaping (String?) -> Void) {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            Task {
                var result: String? = nil
                do {
                    let session = LanguageModelSession(instructions: instructions)
                    let response = try await session.respond(to: "Rewrite this diary text:\n\n" + text)
                    result = clean(response.content)
                } catch {
                    result = nil
                }
                let final = result
                DispatchQueue.main.async { completion(final) }
            }
            return
        }
        #endif
        completion(nil)
    }

    static func clean(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        let quotes: [(Character, Character)] = [("\"", "\""), ("“", "”")]
        for q in quotes {
            if t.count > 1, t.first == q.0, t.last == q.1 {
                t = String(t.dropFirst().dropLast())
            }
        }
        return t
    }
}

extension WritingHelp {
    /// The selected text, or the paragraph the cursor is in when nothing is selected.
    static func selectionForReword() -> (NSRange, String)? {
        guard let tv = textView else { return nil }
        tv.window?.makeFirstResponder(tv)
        if tv.selectedRange().length == 0 {
            tv.selectParagraph(nil)
        }
        var r = tv.selectedRange()
        let ns = tv.string as NSString
        if r.location + r.length > ns.length { return nil }
        // Leave the line break at the end of a paragraph out of the selection.
        while r.length > 0 {
            let last = ns.substring(with: NSRange(location: r.location + r.length - 1, length: 1))
            if last == "\n" || last == " " || last == "\r" { r.length -= 1 } else { break }
        }
        if r.length == 0 { return nil }
        tv.setSelectedRange(r)
        return (r, ns.substring(with: r))
    }

    static func replace(range: NSRange, original: String, with new: String) -> Bool {
        guard let tv = textView else { return false }
        let ns = tv.string as NSString
        if range.location + range.length > ns.length { return false }
        if ns.substring(with: range) != original { return false }
        tv.insertText(new, replacementRange: range)
        return true
    }

    /// One press: take the selection (or current paragraph) and suggest better wording
    /// in a small card under the page.
    static func startReword() {
        let ui = UIState.shared
        guard let sel = selectionForReword() else {
            ui.helpMessage = "Write something first, then press Reword."
            return
        }
        if !Rewriter.available {
            // Older Mac or Apple Intelligence off: fall back to Apple's own popup.
            ui.helpMessage = reword()
            return
        }
        let text = sel.1
        ui.rewordLocation = sel.0.location
        ui.rewordLength = sel.0.length
        ui.rewordOriginal = text
        ui.rewordText = ""
        ui.rewordState = "working"
        Rewriter.rewrite(text) { result in
            guard ui.rewordState == "working", ui.rewordOriginal == text else { return }
            if let r = result, !r.isEmpty {
                ui.rewordText = r
                ui.rewordState = "done"
            } else {
                ui.rewordState = "error"
            }
        }
    }

    static func acceptReword() {
        let ui = UIState.shared
        let range = NSRange(location: ui.rewordLocation, length: ui.rewordLength)
        if replace(range: range, original: ui.rewordOriginal, with: ui.rewordText) {
            ui.rewordState = ""
        } else {
            ui.rewordState = "moved"
        }
    }
}

// MARK: - The writing area (native text view with spelling and grammar checking)

struct PageTextView: NSViewRepresentable {
    let text: Binding<String>
    let fontSize: CGFloat
    let ink: NSColor
    let accent: NSColor
    // Page style (applies to the whole diary; the files stay plain text)
    let justified: Bool
    let firstLineIndent: Bool
    let paragraphSpacing: CGFloat

    static let indentWidth: CGFloat = 28
    /// Empty strip on each side of the text. The scroll bar lives in the right-hand
    /// strip, so it never sits on top of the ends of the lines.
    static let gutter: CGFloat = 18

    private var styleKey: String { "\(justified)|\(firstLineIndent)|\(paragraphSpacing)" }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var styleKey = ""

        init(text: Binding<String>) {
            self.text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            text.wrappedValue = tv.string
        }

        // Tab with several lines selected indents them; Shift+Tab removes one indent.
        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertBacktab(_:)) {
                return shiftLines(textView, indent: false)
            }
            if commandSelector == #selector(NSResponder.insertTab(_:)) {
                let sel = textView.selectedRange()
                let ns = textView.string as NSString
                if sel.length > 0 && sel.location + sel.length <= ns.length
                    && ns.substring(with: sel).contains("\n") {
                    return shiftLines(textView, indent: true)
                }
            }
            return false
        }

        private func shiftLines(_ tv: NSTextView, indent: Bool) -> Bool {
            let ns = tv.string as NSString
            let sel = tv.selectedRange()
            if sel.location + sel.length > ns.length { return true }
            let lines = ns.lineRange(for: sel)
            let block = ns.substring(with: lines)
            let endsWithNewline = block.hasSuffix("\n")
            var parts = block.components(separatedBy: "\n")
            if endsWithNewline { parts.removeLast() }
            let changed: [String] = parts.map { line in
                if indent { return line.isEmpty ? line : "\t" + line }
                if line.hasPrefix("\t") { return String(line.dropFirst()) }
                var l = line
                var n = 0
                while n < 4 && l.hasPrefix(" ") {
                    l.removeFirst()
                    n += 1
                }
                return l
            }
            var result = changed.joined(separator: "\n")
            if endsWithNewline { result += "\n" }
            if result == block { return true }
            if tv.shouldChangeText(in: lines, replacementString: result) {
                tv.replaceCharacters(in: lines, with: result)
                tv.didChangeText()
                let newLength = (result as NSString).length - (endsWithNewline ? 1 : 0)
                tv.setSelectedRange(NSRange(location: lines.location, length: max(0, newLength)))
            }
            return true
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: text)
    }

    private var font: NSFont {
        let base = NSFont.systemFont(ofSize: fontSize)
        if let d = base.fontDescriptor.withDesign(.serif), let f = NSFont(descriptor: d, size: fontSize) {
            return f
        }
        return base
    }

    private func applyStyle(_ tv: NSTextView) {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 9
        p.alignment = justified ? .justified : .left
        // Justified text hyphenates long words so the gaps between words stay even.
        p.hyphenationFactor = justified ? 0.7 : 0
        p.firstLineHeadIndent = firstLineIndent ? PageTextView.indentWidth : 0
        p.paragraphSpacing = paragraphSpacing
        p.tabStops = []
        p.defaultTabInterval = PageTextView.indentWidth
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: ink,
            .paragraphStyle: p
        ]
        tv.defaultParagraphStyle = p
        tv.typingAttributes = attrs
        if let storage = tv.textStorage, storage.length > 0 {
            storage.setAttributes(attrs, range: NSRange(location: 0, length: storage.length))
        }
        tv.insertionPointColor = accent
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        guard let tv = scroll.documentView as? NSTextView else { return scroll }

        tv.delegate = context.coordinator
        tv.drawsBackground = false
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.usesFindBar = true
        tv.textContainerInset = NSSize(width: PageTextView.gutter, height: 2)
        tv.textContainer?.lineFragmentPadding = 5

        // Writing help: red underline = spelling, green/blue underline = grammar.
        // Right-click an underlined word for suggestions.
        WritingHelp.applyLanguage()
        tv.isContinuousSpellCheckingEnabled = true
        tv.isGrammarCheckingEnabled = true
        tv.isAutomaticSpellingCorrectionEnabled = true
        tv.isAutomaticTextReplacementEnabled = true
        tv.isAutomaticTextCompletionEnabled = true
        if #available(macOS 15.0, *) {
            tv.writingToolsBehavior = .complete
        }
        WritingHelp.textView = tv

        tv.string = text.wrappedValue
        applyStyle(tv)
        context.coordinator.styleKey = styleKey

        DispatchQueue.main.async {
            tv.window?.makeFirstResponder(tv)
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.text = text
        guard let tv = scroll.documentView as? NSTextView else { return }
        if tv.string != text.wrappedValue {
            tv.string = text.wrappedValue
            applyStyle(tv)
            context.coordinator.styleKey = styleKey
        } else if context.coordinator.styleKey != styleKey {
            // A page-style setting changed: restyle the text that is already there.
            applyStyle(tv)
            context.coordinator.styleKey = styleKey
        }
    }
}

struct PhotoThumb: View {
    let url: URL

    var body: some View {
        Group {
            if let image = Thumbs.image(for: url) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Theme.rowSelected
                    Image(systemName: "photo")
                        .foregroundStyle(Theme.faint)
                }
            }
        }
        .frame(width: 140, height: 100)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var store: DiaryStore
    @EnvironmentObject var ui: UIState

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 18) {
            privacySection

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Page style").font(.headline)
                Toggle("Justified text (straight left and right edges)", isOn: $ui.justified)
                Toggle("Indent the first line of each paragraph", isOn: $ui.firstLineIndent)
                Picker("Space between paragraphs", selection: $ui.paragraphSpacing) {
                    Text("None").tag(0.0)
                    Text("Small").tag(8.0)
                    Text("Large").tag(16.0)
                }
                .frame(width: 300)
                Picker("English for Reword, spelling and grammar", selection: $ui.englishStyle) {
                    Text("British, refined and polite").tag("british-posh")
                    Text("British, plain").tag("british-plain")
                    Text("American").tag("american")
                }
                .frame(width: 420)
                Text("Tab indents a line; with several lines selected, Tab and Shift+Tab move them in and out.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Colour theme").font(.headline)
                Picker("Theme", selection: $ui.theme) {
                    ForEach(Theme.names, id: \.self) { n in
                        Text(n).tag(n)
                    }
                }
                .labelsHidden()
                .frame(width: 180)
            }

            Divider()

            if !(store.encryptionOn && store.lockState != "unlocked") {
            Group {
            VStack(alignment: .leading, spacing: 6) {
                Text("Diary folder on this Mac").font(.headline)
                Text(store.localFolder.path)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                HStack {
                    Button("Choose…") {
                        if let url = chooseFolder(message: "Choose where your diary is saved on this Mac") {
                            store.setLocalFolder(url)
                        }
                    }
                    Button("Show in Finder") {
                        NSWorkspace.shared.open(store.localFolder)
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Google Drive copy").font(.headline)
                Text(store.driveFolder?.path ?? "Off. Install the Google Drive app for Mac, sign in, then press Detect Google Drive.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                HStack {
                    Button("Detect Google Drive") {
                        if let url = DiaryStore.detectGoogleDrive() {
                            store.setDriveFolder(url)
                        } else {
                            store.status = "Google Drive app not found on this Mac"
                        }
                    }
                    Button("Choose…") {
                        if let url = chooseFolder(message: "Choose a folder inside your Google Drive") {
                            store.setDriveFolder(url)
                        }
                    }
                    if store.driveFolder != nil {
                        Button("Sync Now") { store.syncAll() }
                        Button("Turn Off") { store.setDriveFolder(nil) }
                    }
                }
            }

            Divider()
            }
            }

            Text(store.status.isEmpty ? " " : store.status)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(22)
        }
        .frame(width: 590, height: 640)
    }

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Privacy").font(.headline)
            if !store.encryptionOn {
                Text("Off. Entries are plain text files that other apps can read.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Button("Set Up Lock and Encryption…") { store.showSetup() }
            } else if store.lockState != "unlocked" {
                Text("The diary is locked. Unlock it in the main window first.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                Text("Lock and encryption are on. The diary locks with ⌘L, when the screen sleeps, and after the time below without typing or clicking.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Picker("Lock after inactivity", selection: $store.autoLockMinutes) {
                    Text("1 minute").tag(1)
                    Text("2 minutes").tag(2)
                    Text("5 minutes").tag(5)
                    Text("10 minutes").tag(10)
                    Text("15 minutes").tag(15)
                    Text("30 minutes").tag(30)
                    Text("Never").tag(0)
                }
                .frame(width: 300)
                HStack {
                    Button("Lock Now") { store.lock() }
                    Button("Export as Plain Text…") {
                        if let url = chooseFolder(message: "Choose a folder for readable copies of all entries and photos") {
                            let n = store.exportPlain(to: url)
                            store.status = "Exported \(n) files as plain text"
                        }
                    }
                }
                HStack {
                    SecureField("New passphrase", text: $ui.pass1)
                        .frame(width: 170)
                    SecureField("Again", text: $ui.pass2)
                        .frame(width: 130)
                    Button("Change Passphrase") {
                        let a = ui.pass1
                        let b = ui.pass2
                        if a.count < 8 {
                            store.status = "Use at least 8 characters"
                        } else if a != b {
                            store.status = "The two passphrases are not the same"
                        } else {
                            ui.pass1 = ""
                            ui.pass2 = ""
                            _ = store.changePassphrase(to: a)
                        }
                    }
                }
                if FileManager.default.fileExists(atPath: store.safetyCopyURL.path) {
                    HStack {
                        Text("A plain (not encrypted) safety copy still exists.")
                            .font(.callout)
                            .foregroundStyle(.red)
                        Button("Show in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([store.safetyCopyURL])
                        }
                    }
                }
            }
        }
    }

    private func chooseFolder(message: String) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = message
        panel.prompt = "Choose"
        return panel.runModal() == .OK ? panel.url : nil
    }
}
