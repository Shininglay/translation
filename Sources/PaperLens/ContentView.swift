import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ReaderToolbar()
                DocumentTabBar()
                Divider()

                ZStack {
                    if appState.pdfDocument == nil {
                        EmptyReaderView()
                    } else {
                        PDFKitView()
                    }
                }
            }

            Divider()

            TranslationSidebar()
                .frame(width: 380)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: appState.selectedText) { _, _ in
            appState.scheduleAutoTranslate(
                using: settings.snapshot(),
                isEnabled: settings.autoTranslateEnabled
            )
        }
        .onChange(of: settings.autoTranslateEnabled) { _, isEnabled in
            appState.scheduleAutoTranslate(using: settings.snapshot(), isEnabled: isEnabled)
        }
    }
}

private struct DocumentTabBar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        if !appState.tabs.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(appState.tabs) { tab in
                        HStack(spacing: 6) {
                            Button {
                                appState.selectTab(tab.id)
                            } label: {
                                Text(tab.title)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .buttonStyle(.plain)

                            Button {
                                appState.closeTab(tab.id)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .help("关闭")
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .frame(maxWidth: 220)
                        .background(tab.id == appState.activeTabID ? Color(nsColor: .textBackgroundColor) : Color(nsColor: .controlBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
            }
            .background(.bar)
        }
    }
}

private struct ReaderToolbar: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        HStack(spacing: 10) {
            Button {
                appState.openPDF()
            } label: {
                Label("打开 PDF", systemImage: "folder")
            }
            .buttonStyle(.borderedProminent)

            Text(appState.fileName)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.secondary)

            Spacer(minLength: 16)

            Button {
                appState.goToPreviousPage()
            } label: {
                Image(systemName: "chevron.up")
            }
            .help("上一页")
            .disabled(appState.pdfDocument == nil)

            Text(appState.pageLabel)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(minWidth: 72)

            Button {
                appState.goToNextPage()
            } label: {
                Image(systemName: "chevron.down")
            }
            .help("下一页")
            .disabled(appState.pdfDocument == nil)

            Divider()
                .frame(height: 20)

            Button {
                appState.zoomOut()
            } label: {
                Image(systemName: "minus.magnifyingglass")
            }
            .help("缩小")
            .disabled(appState.pdfDocument == nil)

            Button {
                appState.fitToWidth()
            } label: {
                Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
            }
            .help("适合窗口")
            .disabled(appState.pdfDocument == nil)

            Button {
                appState.zoomIn()
            } label: {
                Image(systemName: "plus.magnifyingglass")
            }
            .help("放大")
            .disabled(appState.pdfDocument == nil)

            Divider()
                .frame(height: 20)

            Button {
                appState.translateSelectedText(using: settings.snapshot())
            } label: {
                Label("翻译选中", systemImage: "text.magnifyingglass")
            }
            .keyboardShortcut(.return, modifiers: [.command])
            .disabled(!appState.hasSelection || appState.isTranslating)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

private struct EmptyReaderView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 56, weight: .regular))
                .foregroundStyle(.secondary)

            Text("打开一篇 PDF 文献")
                .font(.title3.weight(.semibold))

            Button {
                appState.openPDF()
            } label: {
                Label("选择 PDF", systemImage: "folder")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
