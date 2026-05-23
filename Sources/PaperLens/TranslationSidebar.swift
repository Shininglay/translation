import SwiftUI

struct TranslationSidebar: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("翻译")
                    .font(.headline)

                Spacer()

                Button {
                    appState.copyTranslationToPasteboard()
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .help("复制译文")
                .disabled(appState.translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    settingsSection
                    selectedTextSection
                    resultSection

                    if let errorMessage = appState.errorMessage {
                        Text(errorMessage)
                            .font(.callout)
                            .foregroundStyle(.red)
                            .textSelection(.enabled)
                    }
                }
                .padding(16)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("选中后自动翻译", isOn: $settings.autoTranslateEnabled)
                .toggleStyle(.switch)

            Picker("翻译引擎", selection: $settings.provider) {
                ForEach(TranslationProvider.allCases) { provider in
                    Text(provider.title).tag(provider)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: settings.provider) { _, _ in
                settings.applyDefaultsForSelectedProvider()
            }

            LabeledContent("原文语言") {
                Picker("原文语言", selection: $settings.sourceLanguageCode) {
                    ForEach(LanguageOption.sourceLanguages) { language in
                        Text(language.name).tag(language.code)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .trailing)
            }

            LabeledContent("目标语言") {
                Picker("目标语言", selection: $settings.targetLanguageCode) {
                    ForEach(LanguageOption.targetLanguages) { language in
                        Text(language.name).tag(language.code)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: .infinity, alignment: .trailing)
            }

            switch settings.provider {
            case .baiduWebTranslate:
                EmptyView()
            case .freeTranslate:
                EmptyView()
            case .googleTranslate:
                EmptyView()
            case .myMemory:
                EmptyView()
            case .libreTranslate:
                LabeledContent("Endpoint") {
                    TextField("https://libretranslate.com", text: $settings.libreTranslateEndpoint)
                        .textFieldStyle(.roundedBorder)
                }

                LabeledContent("API Key") {
                    SecureField("可选", text: $settings.libreTranslateAPIKey)
                        .textFieldStyle(.roundedBorder)
                }
            case .baiduTranslate:
                LabeledContent("AppID") {
                    TextField("百度翻译开放平台 AppID", text: $settings.baiduAppID)
                        .textFieldStyle(.roundedBorder)
                }

                LabeledContent("Secret Key") {
                    SecureField("百度翻译密钥", text: $settings.baiduSecretKey)
                        .textFieldStyle(.roundedBorder)
                }
            case .openAICompatible, .deepSeek, .qwenDashScope, .zhipu, .moonshot, .siliconFlow, .customAI:
                LabeledContent("Endpoint") {
                    TextField(settings.provider.defaultEndpoint ?? "https://api.example.com/v1/chat/completions", text: $settings.aiEndpoint)
                        .textFieldStyle(.roundedBorder)
                }

                LabeledContent("Model") {
                    TextField(settings.provider.defaultModel ?? "model-name", text: $settings.aiModel)
                        .textFieldStyle(.roundedBorder)
                }

                LabeledContent("API Key") {
                    SecureField("粘贴当前服务商的 API Key", text: $settings.aiAPIKey)
                        .textFieldStyle(.roundedBorder)
                }
            case .ollama:
                LabeledContent("Endpoint") {
                    TextField("http://localhost:11434", text: $settings.ollamaEndpoint)
                        .textFieldStyle(.roundedBorder)
                }

                LabeledContent("Model") {
                    TextField("qwen2.5:7b", text: $settings.ollamaModel)
                        .textFieldStyle(.roundedBorder)
                }
            }

            Toggle("学术翻译模式", isOn: $settings.academicModeEnabled)
                .toggleStyle(.switch)

            VStack(alignment: .leading, spacing: 6) {
                Text("术语表")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextEditor(text: $settings.glossaryText)
                    .font(.callout)
                    .frame(minHeight: 78)
                    .padding(6)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private var selectedTextSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("选中原文")
                .font(.subheadline.weight(.semibold))

            TextEditor(text: selectedTextBinding)
                .font(.body)
                .frame(minHeight: 150)
                .padding(6)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))

            Button {
                appState.translateSelectedText(using: settings.snapshot())
            } label: {
                if appState.isTranslating {
                    Label("翻译中", systemImage: "hourglass")
                } else {
                    Label("翻译选中内容", systemImage: "text.magnifyingglass")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(!appState.hasSelection || appState.isTranslating)
        }
    }

    private var resultSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("译文")
                    .font(.subheadline.weight(.semibold))

                Spacer()

                if appState.isTranslating {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            TextEditor(text: translatedTextBinding)
                .font(.body)
                .frame(minHeight: 220)
                .padding(6)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private var selectedTextBinding: Binding<String> {
        Binding(
            get: { appState.selectedText },
            set: { appState.selectedText = $0 }
        )
    }

    private var translatedTextBinding: Binding<String> {
        Binding(
            get: { appState.translatedText },
            set: { appState.translatedText = $0 }
        )
    }
}
