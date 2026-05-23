import AppKit
import Foundation
import PDFKit

struct PDFTab: Identifiable {
    let id: UUID
    let document: PDFDocument
    let fileURL: URL
    var selectedText: String
    var translatedText: String
    var errorMessage: String?
    var pageLabel: String

    var title: String {
        fileURL.deletingPathExtension().lastPathComponent
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var tabs: [PDFTab] = []
    @Published var activeTabID: PDFTab.ID?
    @Published var selectedText = ""
    @Published var translatedText = ""
    @Published var errorMessage: String?
    @Published var isTranslating = false
    @Published var pageLabel = "0 / 0"

    private weak var pdfView: PDFView?
    private var autoTranslateTask: Task<Void, Never>?
    private var translationTask: Task<Void, Never>?
    private var translationGeneration = 0
    private var lastAutoTranslateKey = ""

    var pdfDocument: PDFDocument? {
        activeTab?.document
    }

    var fileURL: URL? {
        activeTab?.fileURL
    }

    var fileName: String {
        fileURL?.lastPathComponent ?? "未打开 PDF"
    }

    var hasSelection: Bool {
        !selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func openPDF() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.pdf]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.title = "选择 PDF 文献"

        guard panel.runModal() == .OK else {
            return
        }

        for url in panel.urls {
            loadPDF(from: url)
        }
    }

    func loadPDF(from url: URL) {
        guard let document = PDFDocument(url: url) else {
            errorMessage = "这个文件无法作为 PDF 打开。"
            return
        }

        let tab = PDFTab(
            id: UUID(),
            document: document,
            fileURL: url,
            selectedText: "",
            translatedText: "",
            errorMessage: nil,
            pageLabel: document.pageCount > 0 ? "1 / \(document.pageCount)" : "0 / 0"
        )

        tabs.append(tab)
        selectTab(tab.id)
    }

    func selectTab(_ id: PDFTab.ID) {
        guard tabs.contains(where: { $0.id == id }) else { return }

        persistActiveTabState()
        autoTranslateTask?.cancel()
        translationTask?.cancel()
        isTranslating = false
        activeTabID = id
        loadActiveTabState()
        showActiveDocumentInPDFView()
    }

    func closeTab(_ id: PDFTab.ID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let wasActive = activeTabID == id

        tabs.remove(at: index)

        guard wasActive else { return }

        autoTranslateTask?.cancel()
        translationTask?.cancel()
        isTranslating = false

        if tabs.isEmpty {
            activeTabID = nil
            selectedText = ""
            translatedText = ""
            errorMessage = nil
            pageLabel = "0 / 0"
            pdfView?.clearSelection()
            pdfView?.document = nil
        } else {
            let nextIndex = min(index, tabs.count - 1)
            activeTabID = tabs[nextIndex].id
            loadActiveTabState()
            showActiveDocumentInPDFView()
        }
    }

    func attachPDFView(_ view: PDFView) {
        pdfView = view
        showActiveDocumentInPDFView()
        updatePageLabel()
    }

    func updateSelection(from view: PDFView) {
        guard view.document === pdfDocument else { return }

        selectedText = view.currentSelection?.string?.cleanedForTranslation ?? ""
        errorMessage = nil
        persistActiveTabState()
    }

    func updatePageLabel() {
        guard let document = pdfDocument else {
            pageLabel = "0 / 0"
            persistActiveTabState()
            return
        }

        guard let page = pdfView?.currentPage else {
            pageLabel = document.pageCount > 0 ? "1 / \(document.pageCount)" : "0 / 0"
            persistActiveTabState()
            return
        }

        let pageIndex = document.index(for: page) + 1
        pageLabel = "\(max(pageIndex, 1)) / \(document.pageCount)"
        persistActiveTabState()
    }

    func goToPreviousPage() {
        pdfView?.goToPreviousPage(nil)
        updatePageLabel()
    }

    func goToNextPage() {
        pdfView?.goToNextPage(nil)
        updatePageLabel()
    }

    func zoomIn() {
        guard let pdfView else { return }
        pdfView.scaleFactor = min(pdfView.scaleFactor * 1.15, pdfView.maxScaleFactor)
    }

    func zoomOut() {
        guard let pdfView else { return }
        pdfView.scaleFactor = max(pdfView.scaleFactor / 1.15, pdfView.minScaleFactor)
    }

    func fitToWidth() {
        pdfView?.autoScales = true
    }

    func translateSelectedText(using settings: TranslationSettingsSnapshot) {
        autoTranslateTask?.cancel()
        startTranslation(
            text: selectedText,
            settings: settings,
            emptySelectionMessage: "先在 PDF 中选中一段文字。"
        )
    }

    func scheduleAutoTranslate(using settings: TranslationSettingsSnapshot, isEnabled: Bool) {
        autoTranslateTask?.cancel()

        let text = selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isEnabled else {
            return
        }

        guard !text.isEmpty else {
            lastAutoTranslateKey = ""
            translatedText = ""
            errorMessage = nil
            persistActiveTabState()
            return
        }

        let key = autoTranslateKey(text: text, settings: settings)
        guard key != lastAutoTranslateKey else {
            return
        }

        autoTranslateTask = Task { @MainActor [weak self, text, settings, key] in
            do {
                try await Task.sleep(for: .milliseconds(550))
                try Task.checkCancellation()

                self?.lastAutoTranslateKey = key
                self?.startTranslation(text: text, settings: settings, emptySelectionMessage: nil)
            } catch is CancellationError {
                return
            } catch {
                return
            }
        }
    }

    private func startTranslation(
        text rawText: String,
        settings: TranslationSettingsSnapshot,
        emptySelectionMessage: String?
    ) {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            if let emptySelectionMessage {
                errorMessage = emptySelectionMessage
            }
            return
        }

        translationTask?.cancel()
        translationGeneration += 1
        let generation = translationGeneration
        let tabID = activeTabID

        isTranslating = true
        errorMessage = nil
        translatedText = ""
        persistActiveTabState()

        translationTask = Task { @MainActor in
            do {
                let result = try await TranslatorService.translate(text: text, settings: settings)
                try Task.checkCancellation()
                guard generation == translationGeneration else { return }
                guard activeTabID == tabID else { return }

                translatedText = result
                isTranslating = false
                persistActiveTabState()
            } catch is CancellationError {
                guard generation == translationGeneration else { return }
                isTranslating = false
            } catch {
                guard generation == translationGeneration else { return }
                guard activeTabID == tabID else { return }

                translatedText = ""
                errorMessage = error.localizedDescription
                isTranslating = false
                persistActiveTabState()
            }
        }
    }

    func copyTranslationToPasteboard() {
        let text = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private func autoTranslateKey(text: String, settings: TranslationSettingsSnapshot) -> String {
        [
            text,
            settings.provider.rawValue,
            activeTabID?.uuidString ?? "",
            settings.sourceLanguageCode,
            settings.targetLanguageCode,
            settings.aiEndpoint,
            settings.aiModel,
            settings.baiduAppID,
            settings.academicModeEnabled ? "academic" : "plain",
            settings.glossaryText,
            settings.ollamaEndpoint,
            settings.ollamaModel,
            settings.libreTranslateEndpoint
        ].joined(separator: "\u{1F}")
    }

    private var activeTab: PDFTab? {
        guard let activeTabID else { return nil }
        return tabs.first { $0.id == activeTabID }
    }

    private var activeTabIndex: Int? {
        guard let activeTabID else { return nil }
        return tabs.firstIndex { $0.id == activeTabID }
    }

    private func loadActiveTabState() {
        guard let activeTab else {
            selectedText = ""
            translatedText = ""
            errorMessage = nil
            pageLabel = "0 / 0"
            return
        }

        selectedText = activeTab.selectedText
        translatedText = activeTab.translatedText
        errorMessage = activeTab.errorMessage
        pageLabel = activeTab.pageLabel
    }

    private func persistActiveTabState() {
        guard let index = activeTabIndex else { return }

        tabs[index].selectedText = selectedText
        tabs[index].translatedText = translatedText
        tabs[index].errorMessage = errorMessage
        tabs[index].pageLabel = pageLabel
    }

    private func showActiveDocumentInPDFView() {
        guard let pdfView else { return }

        pdfView.clearSelection()
        if pdfView.document !== pdfDocument {
            pdfView.document = nil
            pdfView.document = pdfDocument
            pdfView.autoScales = true
        }
        updatePageLabel()
    }
}

private extension String {
    var cleanedForTranslation: String {
        components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }
}
