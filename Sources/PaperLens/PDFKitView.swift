import PDFKit
import SwiftUI

struct PDFKitView: NSViewRepresentable {
    @EnvironmentObject private var appState: AppState

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        pdfView.backgroundColor = .controlBackgroundColor
        pdfView.displayDirection = .vertical
        pdfView.displayMode = .singlePageContinuous
        pdfView.displaysPageBreaks = true
        pdfView.maxScaleFactor = 4.0
        pdfView.minScaleFactor = 0.25

        context.coordinator.install(on: pdfView, appState: appState)
        appState.attachPDFView(pdfView)
        return pdfView
    }

    func updateNSView(_ pdfView: PDFView, context: Context) {
        if pdfView.document !== appState.pdfDocument {
            pdfView.clearSelection()
            pdfView.document = nil
            pdfView.document = appState.pdfDocument
            pdfView.autoScales = true
            appState.attachPDFView(pdfView)
        }
    }

    final class Coordinator: NSObject {
        private var observers: [NSObjectProtocol] = []

        func install(on pdfView: PDFView, appState: AppState) {
            observers.append(
                NotificationCenter.default.addObserver(
                    forName: Notification.Name.PDFViewSelectionChanged,
                    object: pdfView,
                    queue: .main
                ) { [weak pdfView, weak appState] _ in
                    guard let pdfView else { return }
                    Task { @MainActor in
                        appState?.updateSelection(from: pdfView)
                    }
                }
            )

            observers.append(
                NotificationCenter.default.addObserver(
                    forName: Notification.Name.PDFViewPageChanged,
                    object: pdfView,
                    queue: .main
                ) { [weak appState] _ in
                    Task { @MainActor in
                        appState?.updatePageLabel()
                    }
                }
            )
        }

        deinit {
            for observer in observers {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }
}
