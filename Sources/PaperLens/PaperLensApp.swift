import SwiftUI

@main
struct PaperLensApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var settings = SettingsStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(settings)
                .frame(minWidth: 1080, minHeight: 680)
        }
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开 PDF...") {
                    appState.openPDF()
                }
                .keyboardShortcut("o", modifiers: [.command])
            }

            CommandMenu("翻译") {
                Button("翻译选中内容") {
                    appState.translateSelectedText(using: settings.snapshot())
                }
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(!appState.hasSelection || appState.isTranslating)
            }
        }
    }
}
