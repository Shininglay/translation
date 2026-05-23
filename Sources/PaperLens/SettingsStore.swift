import Foundation

enum TranslationProvider: String, CaseIterable, Identifiable, Sendable {
    case baiduWebTranslate
    case freeTranslate
    case googleTranslate
    case myMemory
    case libreTranslate
    case baiduTranslate
    case openAICompatible
    case deepSeek
    case qwenDashScope
    case zhipu
    case moonshot
    case siliconFlow
    case customAI
    case ollama

    var id: String { rawValue }

    var title: String {
        switch self {
        case .baiduWebTranslate:
            "百度免费"
        case .freeTranslate:
            "海外免费"
        case .googleTranslate:
            "Google 免费"
        case .myMemory:
            "MyMemory 免费"
        case .libreTranslate:
            "LibreTranslate"
        case .baiduTranslate:
            "百度 API"
        case .openAICompatible:
            "OpenAI 官方"
        case .deepSeek:
            "DeepSeek"
        case .qwenDashScope:
            "通义千问"
        case .zhipu:
            "智谱 GLM"
        case .moonshot:
            "Kimi Moonshot"
        case .siliconFlow:
            "SiliconFlow"
        case .customAI:
            "自定义 AI"
        case .ollama:
            "Ollama 本地"
        }
    }

    var isAIChatProvider: Bool {
        switch self {
        case .openAICompatible, .deepSeek, .qwenDashScope, .zhipu, .moonshot, .siliconFlow, .customAI:
            true
        case .baiduWebTranslate, .freeTranslate, .googleTranslate, .myMemory, .libreTranslate, .baiduTranslate, .ollama:
            false
        }
    }

    var defaultEndpoint: String? {
        switch self {
        case .openAICompatible:
            "https://api.openai.com/v1/chat/completions"
        case .deepSeek:
            "https://api.deepseek.com/chat/completions"
        case .qwenDashScope:
            "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"
        case .zhipu:
            "https://open.bigmodel.cn/api/paas/v4/chat/completions"
        case .moonshot:
            "https://api.moonshot.cn/v1/chat/completions"
        case .siliconFlow:
            "https://api.siliconflow.cn/v1/chat/completions"
        case .customAI:
            "https://your-provider.example/v1/chat/completions"
        case .baiduWebTranslate, .freeTranslate, .googleTranslate, .myMemory, .libreTranslate, .baiduTranslate, .ollama:
            nil
        }
    }

    var defaultModel: String? {
        switch self {
        case .openAICompatible:
            "gpt-4.1"
        case .deepSeek:
            "deepseek-v4-pro"
        case .qwenDashScope:
            "qwen-plus"
        case .zhipu:
            "glm-5.1"
        case .moonshot:
            "moonshot-v1-8k"
        case .siliconFlow:
            "Pro/zai-org/GLM-4.7"
        case .customAI:
            "your-model-name"
        case .baiduWebTranslate, .freeTranslate, .googleTranslate, .myMemory, .libreTranslate, .baiduTranslate, .ollama:
            nil
        }
    }
}

struct LanguageOption: Identifiable, Hashable {
    let code: String
    let name: String

    var id: String { code }

    static let sourceLanguages = [
        LanguageOption(code: "auto", name: "自动检测"),
        LanguageOption(code: "en", name: "英语"),
        LanguageOption(code: "zh-CN", name: "简体中文"),
        LanguageOption(code: "zh-TW", name: "繁体中文"),
        LanguageOption(code: "ja", name: "日语"),
        LanguageOption(code: "ko", name: "韩语"),
        LanguageOption(code: "fr", name: "法语"),
        LanguageOption(code: "de", name: "德语"),
        LanguageOption(code: "es", name: "西班牙语")
    ]

    static let targetLanguages = [
        LanguageOption(code: "zh-CN", name: "简体中文"),
        LanguageOption(code: "zh-TW", name: "繁体中文"),
        LanguageOption(code: "en", name: "英语"),
        LanguageOption(code: "ja", name: "日语"),
        LanguageOption(code: "ko", name: "韩语"),
        LanguageOption(code: "fr", name: "法语"),
        LanguageOption(code: "de", name: "德语"),
        LanguageOption(code: "es", name: "西班牙语")
    ]

    static func name(for code: String) -> String {
        (sourceLanguages + targetLanguages).first { $0.code == code }?.name ?? code
    }
}

struct TranslationSettingsSnapshot: Sendable {
    let provider: TranslationProvider
    let sourceLanguageCode: String
    let targetLanguageCode: String
    let targetLanguageName: String
    let aiEndpoint: String
    let aiModel: String
    let aiAPIKey: String
    let academicModeEnabled: Bool
    let glossaryText: String
    let ollamaEndpoint: String
    let ollamaModel: String
    let libreTranslateEndpoint: String
    let libreTranslateAPIKey: String
    let baiduAppID: String
    let baiduSecretKey: String
}

@MainActor
final class SettingsStore: ObservableObject {
    @Published var autoTranslateEnabled: Bool {
        didSet { defaults.set(autoTranslateEnabled, forKey: Keys.autoTranslateEnabled) }
    }

    @Published var provider: TranslationProvider {
        didSet { defaults.set(provider.rawValue, forKey: Keys.provider) }
    }

    @Published var sourceLanguageCode: String {
        didSet { defaults.set(sourceLanguageCode, forKey: Keys.sourceLanguageCode) }
    }

    @Published var targetLanguageCode: String {
        didSet { defaults.set(targetLanguageCode, forKey: Keys.targetLanguageCode) }
    }

    @Published var aiEndpoint: String {
        didSet { defaults.set(aiEndpoint, forKey: Keys.aiEndpoint) }
    }

    @Published var aiModel: String {
        didSet { defaults.set(aiModel, forKey: Keys.aiModel) }
    }

    @Published var aiAPIKey = ""

    @Published var academicModeEnabled: Bool {
        didSet { defaults.set(academicModeEnabled, forKey: Keys.academicModeEnabled) }
    }

    @Published var glossaryText: String {
        didSet { defaults.set(glossaryText, forKey: Keys.glossaryText) }
    }

    @Published var ollamaEndpoint: String {
        didSet { defaults.set(ollamaEndpoint, forKey: Keys.ollamaEndpoint) }
    }

    @Published var ollamaModel: String {
        didSet { defaults.set(ollamaModel, forKey: Keys.ollamaModel) }
    }

    @Published var libreTranslateEndpoint: String {
        didSet { defaults.set(libreTranslateEndpoint, forKey: Keys.libreTranslateEndpoint) }
    }

    @Published var libreTranslateAPIKey = ""

    @Published var baiduAppID: String {
        didSet { defaults.set(baiduAppID, forKey: Keys.baiduAppID) }
    }

    @Published var baiduSecretKey = ""

    private var defaults: UserDefaults { .standard }

    init() {
        let storedDefaults = UserDefaults.standard
        let storedProvider = TranslationProvider(rawValue: storedDefaults.string(forKey: Keys.provider) ?? "")
        let initialProvider: TranslationProvider
        switch storedProvider {
        case .baiduTranslate, .freeTranslate, .googleTranslate, .myMemory, nil:
            initialProvider = .baiduWebTranslate
        default:
            initialProvider = storedProvider ?? .baiduWebTranslate
        }
        let initialTargetLanguageCode = storedDefaults.string(forKey: Keys.targetLanguageCode)
            ?? SettingsStore.legacyTargetLanguageCode(from: storedDefaults.string(forKey: Keys.legacyTargetLanguage))
            ?? "zh-CN"
        let storedAIEndpoint = storedDefaults.string(forKey: Keys.aiEndpoint)
        let legacyAIEndpoint = storedDefaults.string(forKey: Keys.legacyOpenAIEndpoint)
        let storedAIModel = storedDefaults.string(forKey: Keys.aiModel)
        let legacyAIModel = storedDefaults.string(forKey: Keys.legacyOpenAIModel)

        autoTranslateEnabled = storedDefaults.object(forKey: Keys.autoTranslateEnabled) as? Bool ?? true
        provider = initialProvider
        sourceLanguageCode = storedDefaults.string(forKey: Keys.sourceLanguageCode) ?? "auto"
        targetLanguageCode = initialTargetLanguageCode
        aiEndpoint = storedAIEndpoint
            ?? legacyAIEndpoint
            ?? initialProvider.defaultEndpoint
            ?? "https://api.openai.com/v1/chat/completions"
        aiModel = storedAIModel
            ?? legacyAIModel
            ?? initialProvider.defaultModel
            ?? "gpt-4.1"
        academicModeEnabled = storedDefaults.object(forKey: Keys.academicModeEnabled) as? Bool ?? true
        glossaryText = storedDefaults.string(forKey: Keys.glossaryText) ?? ""
        ollamaEndpoint = storedDefaults.string(forKey: Keys.ollamaEndpoint) ?? "http://localhost:11434"
        ollamaModel = storedDefaults.string(forKey: Keys.ollamaModel) ?? "qwen2.5:7b"
        libreTranslateEndpoint = storedDefaults.string(forKey: Keys.libreTranslateEndpoint) ?? "https://libretranslate.com"
        baiduAppID = storedDefaults.string(forKey: Keys.baiduAppID) ?? ""
    }

    func snapshot() -> TranslationSettingsSnapshot {
        TranslationSettingsSnapshot(
            provider: provider,
            sourceLanguageCode: sourceLanguageCode,
            targetLanguageCode: targetLanguageCode,
            targetLanguageName: LanguageOption.name(for: targetLanguageCode),
            aiEndpoint: aiEndpoint,
            aiModel: aiModel,
            aiAPIKey: aiAPIKey,
            academicModeEnabled: academicModeEnabled,
            glossaryText: glossaryText,
            ollamaEndpoint: ollamaEndpoint,
            ollamaModel: ollamaModel,
            libreTranslateEndpoint: libreTranslateEndpoint,
            libreTranslateAPIKey: libreTranslateAPIKey,
            baiduAppID: baiduAppID,
            baiduSecretKey: baiduSecretKey
        )
    }

    func applyDefaultsForSelectedProvider() {
        guard provider.isAIChatProvider else { return }

        if provider != .customAI, let endpoint = provider.defaultEndpoint {
            aiEndpoint = endpoint
        }

        if provider != .customAI, let model = provider.defaultModel {
            aiModel = model
        }
    }

    private static func legacyTargetLanguageCode(from value: String?) -> String? {
        switch value?.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "简体中文", "中文", "Chinese", "zh-CN":
            "zh-CN"
        case "繁体中文", "zh-TW":
            "zh-TW"
        case "英语", "English", "en":
            "en"
        case "日语", "Japanese", "ja":
            "ja"
        case "韩语", "Korean", "ko":
            "ko"
        case "法语", "French", "fr":
            "fr"
        case "德语", "German", "de":
            "de"
        case "西班牙语", "Spanish", "es":
            "es"
        default:
            nil
        }
    }
}

private enum Keys {
    static let autoTranslateEnabled = "translation.autoTranslateEnabled"
    static let provider = "translation.provider"
    static let legacyTargetLanguage = "translation.targetLanguage"
    static let sourceLanguageCode = "translation.sourceLanguageCode"
    static let targetLanguageCode = "translation.targetLanguageCode"
    static let aiEndpoint = "translation.aiEndpoint"
    static let aiModel = "translation.aiModel"
    static let legacyOpenAIEndpoint = "translation.openAIEndpoint"
    static let legacyOpenAIModel = "translation.openAIModel"
    static let academicModeEnabled = "translation.academicModeEnabled"
    static let glossaryText = "translation.glossaryText"
    static let ollamaEndpoint = "translation.ollamaEndpoint"
    static let ollamaModel = "translation.ollamaModel"
    static let libreTranslateEndpoint = "translation.libreTranslateEndpoint"
    static let baiduAppID = "translation.baiduAppID"
}
