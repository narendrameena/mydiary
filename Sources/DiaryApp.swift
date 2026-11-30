import SwiftUI

@main
struct DiaryApp: App {
    private let store = DiaryStore.shared
    private let ui = UIState.shared

    var body: some Scene {
        Window("My Diary", id: "main") {
            ContentView()
                .environmentObject(store)
                .environmentObject(ui)
                .frame(minWidth: 720, minHeight: 520)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Entry") {
                    store.newEntry()
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Save and Sync Now") {
                    store.flush()
                    if store.driveFolder != nil { store.syncAll() }
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("Lock My Diary") {
                    store.lock()
                }
                .keyboardShortcut("l", modifiers: .command)

                Button("Reword Selection") {
                    WritingHelp.startReword()
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("Show or Hide Sidebar") {
                    ui.showSidebar.toggle()
                }
                .keyboardShortcut("s", modifiers: [.command, .control])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(store)
                .environmentObject(ui)
        }
    }
}
