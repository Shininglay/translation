import CryptoKit
import Foundation

enum TranslatorError: LocalizedError {
    case invalidURL(String)
    case missingAPIKey(String)
    case httpError(Int, String)
    case emptyResponse
    case invalidResponse(String)
    case serviceError(String, String)

    var errorDescription: String? {
        switch self {
        case let .invalidURL(value):
            "翻译服务地址无效：\(value)"
        case let .missingAPIKey(provider):
            "使用 \(provider) 时需要填写 API Key。"
        case let .httpError(status, body):
            "翻译请求失败（HTTP \(status)）：\(body)"
        case .emptyResponse:
            "翻译服务没有返回可用内容。"
        case let .invalidResponse(provider):
            "\(provider) 返回了无法识别的结果。"
        case let .serviceError(provider, message):
            "\(provider) 请求失败：\(message)"
        }
    }
}

struct TranslatorService {
    static func translate(text: String, settings: TranslationSettingsSnapshot) async throws -> String {
        switch settings.provider {
        case .baiduWebTranslate:
            try await translateWithBaiduWeb(text: text, settings: settings)
        case .freeTranslate:
            try await translateWithFreeFallback(text: text, settings: settings)
        case .googleTranslate:
            try await translateWithGoogle(text: text, settings: settings)
        case .myMemory:
            try await translateWithMyMemory(text: text, settings: settings)
        case .libreTranslate:
            try await translateWithLibreTranslate(text: text, settings: settings)
        case .baiduTranslate:
            try await translateWithBaiduAPI(text: text, settings: settings)
        case .openAICompatible, .deepSeek, .qwenDashScope, .zhipu, .moonshot, .siliconFlow, .customAI:
            try await translateWithAIChatAPI(text: text, settings: settings)
        case .ollama:
            try await translateWithOllama(text: text, settings: settings)
        }
    }

    private static func translateWithFreeFallback(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        do {
            return try await translateWithBaiduWeb(text: text, settings: settings)
        } catch {
            do {
                return try await translateWithGoogle(text: text, settings: settings)
            } catch {
                return try await translateWithMyMemory(text: text, settings: settings)
            }
        }
    }

    private static func translateWithBaiduWeb(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        let timestamp = Int(Date().timeIntervalSince1970)
        let nonce = randomNumericString(length: 8)
        let milliseconds = Int(Date().timeIntervalSince1970 * 1000)
        var queryItems = [
            URLQueryItem(name: "from", value: baiduLanguageCode(for: settings.sourceLanguageCode)),
            URLQueryItem(name: "to", value: baiduLanguageCode(for: settings.targetLanguageCode)),
            URLQueryItem(name: "query", value: text),
            URLQueryItem(name: "sign", value: baiduWebSign(text)),
            URLQueryItem(name: "shouldDetectLang", value: "1"),
            URLQueryItem(name: "isSwapLang", value: "0"),
            URLQueryItem(name: "_", value: String(milliseconds)),
            URLQueryItem(name: "timestamp", value: String(timestamp)),
            URLQueryItem(name: "nonce", value: nonce)
        ]
        queryItems.append(URLQueryItem(name: "reqSign", value: baiduWebRequestSign(queryItems)))

        var components = URLComponents(string: "https://fanyi.baidu.com/applet/v2/translate")
        components?.queryItems = queryItems
        guard let url = components?.url else {
            throw TranslatorError.invalidURL("百度免费")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("https://fanyi.baidu.com/", forHTTPHeaderField: "Referer")
        request.setValue("Mozilla/5.0 PaperLens", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(BaiduWebResponse.self, from: data)
        if decoded.errno != 0 {
            throw TranslatorError.serviceError("百度免费", decoded.errmsg ?? "错误码 \(decoded.errno)")
        }

        let translated = (decoded.data?.trans ?? [])
            .map(\.dst)
            .joined(separator: "\n")
            .cleanedModelOutput
        if !translated.isEmpty {
            return translated
        }

        let wordMeans = decoded.data?.dict?.word_means?.joined(separator: "；").cleanedModelOutput ?? ""
        guard !wordMeans.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return wordMeans
    }

    private static func translateWithGoogle(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")
        components?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: settings.sourceLanguageCode),
            URLQueryItem(name: "tl", value: settings.targetLanguageCode),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]

        guard let url = components?.url else {
            throw TranslatorError.invalidURL("Google Translate")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("Mozilla/5.0 PaperLens", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [Any],
            let segments = root.first as? [Any]
        else {
            throw TranslatorError.invalidResponse("Google Translate")
        }

        let translated = segments
            .compactMap { segment -> String? in
                guard let values = segment as? [Any] else { return nil }
                return values.first as? String
            }
            .joined()
            .cleanedModelOutput

        guard !translated.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return translated
    }

    private static func translateWithMyMemory(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        let sourceLanguage = settings.sourceLanguageCode == "auto" ? "en" : settings.sourceLanguageCode
        var components = URLComponents(string: "https://api.mymemory.translated.net/get")
        components?.queryItems = [
            URLQueryItem(name: "q", value: text),
            URLQueryItem(name: "langpair", value: "\(sourceLanguage)|\(settings.targetLanguageCode)")
        ]

        guard let url = components?.url else {
            throw TranslatorError.invalidURL("MyMemory")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("PaperLens", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(MyMemoryResponse.self, from: data)
        if let status = decoded.responseStatus, status >= 400 {
            throw TranslatorError.httpError(status, decoded.responseDetails ?? "MyMemory 请求失败")
        }

        guard let content = decoded.responseData?.translatedText?.cleanedModelOutput, !content.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return content
    }

    private static func translateWithLibreTranslate(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        let endpoint = normalizedLibreTranslateEndpoint(settings.libreTranslateEndpoint)
        guard let url = URL(string: endpoint) else {
            throw TranslatorError.invalidURL(settings.libreTranslateEndpoint)
        }

        let apiKey = settings.libreTranslateAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = LibreTranslateRequest(
            q: text,
            source: settings.sourceLanguageCode,
            target: settings.targetLanguageCode,
            format: "text",
            api_key: apiKey.isEmpty ? nil : apiKey
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(LibreTranslateResponse.self, from: data)
        guard let content = decoded.translatedText?.cleanedModelOutput, !content.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return content
    }

    private static func translateWithBaiduAPI(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        let appID = settings.baiduAppID.trimmingCharacters(in: .whitespacesAndNewlines)
        let secretKey = settings.baiduSecretKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !appID.isEmpty, !secretKey.isEmpty else {
            throw TranslatorError.missingAPIKey("百度 API")
        }

        guard let url = URL(string: "https://fanyi-api.baidu.com/api/trans/vip/translate") else {
            throw TranslatorError.invalidURL("百度 API")
        }

        let salt = String(Int(Date().timeIntervalSince1970 * 1000))
        let sign = md5Hex(appID + text + salt + secretKey)
        let body = formURLEncodedData([
            URLQueryItem(name: "q", value: text),
            URLQueryItem(name: "from", value: baiduLanguageCode(for: settings.sourceLanguageCode)),
            URLQueryItem(name: "to", value: baiduLanguageCode(for: settings.targetLanguageCode)),
            URLQueryItem(name: "appid", value: appID),
            URLQueryItem(name: "salt", value: salt),
            URLQueryItem(name: "sign", value: sign)
        ])

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(BaiduTranslateResponse.self, from: data)
        if let errorCode = decoded.error_code {
            throw TranslatorError.serviceError("百度 API", "\(errorCode) \(decoded.error_msg ?? "")".trimmingCharacters(in: .whitespacesAndNewlines))
        }

        let translated = (decoded.trans_result ?? [])
            .map(\.dst)
            .joined(separator: "\n")
            .cleanedModelOutput

        guard !translated.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return translated
    }

    private static func translateWithAIChatAPI(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        let endpoint = settings.aiEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: endpoint), let host = url.host else {
            throw TranslatorError.invalidURL(endpoint)
        }

        let apiKey = settings.aiAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if host.contains("openai.com"), apiKey.isEmpty {
            throw TranslatorError.missingAPIKey(settings.provider.title)
        }

        if settings.provider.isAIChatProvider, apiKey.isEmpty {
            throw TranslatorError.missingAPIKey(settings.provider.title)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 45
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !apiKey.isEmpty {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let model = settings.aiModel.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = ChatCompletionRequest(
            model: model,
            messages: promptMessages(text: text, settings: settings),
            temperature: temperature(for: model, provider: settings.provider),
            stream: false
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = decoded.choices.first?.message.content.cleanedModelOutput, !content.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return content
    }

    private static func translateWithOllama(
        text: String,
        settings: TranslationSettingsSnapshot
    ) async throws -> String {
        let endpoint = normalizedOllamaChatEndpoint(settings.ollamaEndpoint)
        guard let url = URL(string: endpoint) else {
            throw TranslatorError.invalidURL(settings.ollamaEndpoint)
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = OllamaChatRequest(
            model: settings.ollamaModel.trimmingCharacters(in: .whitespacesAndNewlines),
            messages: promptMessages(text: text, settings: settings),
            stream: false,
            options: OllamaOptions(temperature: 0.2)
        )
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response, data: data)

        let decoded = try JSONDecoder().decode(OllamaChatResponse.self, from: data)
        guard let content = decoded.message?.content.cleanedModelOutput, !content.isEmpty else {
            throw TranslatorError.emptyResponse
        }

        return content
    }

    private static func promptMessages(text: String, settings: TranslationSettingsSnapshot) -> [ChatMessage] {
        let glossary = settings.glossaryText.trimmingCharacters(in: .whitespacesAndNewlines)
        let glossaryInstruction = glossary.isEmpty
            ? ""
            : """

            Mandatory glossary. Follow these term mappings when applicable:
            \(glossary)
            """

        let academicInstruction = settings.academicModeEnabled
            ? """
            You are a senior academic translator. Translate selected passages from research papers into \(settings.targetLanguageName).
            Use precise academic style, avoid casual wording, keep the logic explicit, and prefer established terminology in the target language.
            Preserve citations, references, equations, variable names, abbreviations, units, table/figure labels, and paragraph breaks.
            If a technical term is ambiguous, keep the English term in parentheses the first time.
            Return only the translation; do not explain, summarize, or add notes.
            \(glossaryInstruction)
            """
            : """
            Translate the selected text into \(settings.targetLanguageName). Preserve citations, equations, variable names, paragraph breaks, and technical terms. Return only the translation.
            \(glossaryInstruction)
            """

        return [
            ChatMessage(role: "system", content: academicInstruction),
            ChatMessage(role: "user", content: text)
        ]
    }

    private static func validate(response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            return
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let body = readableErrorBody(from: data)
            throw TranslatorError.httpError(httpResponse.statusCode, friendlyHTTPError(status: httpResponse.statusCode, body: body))
        }
    }

    private static func friendlyHTTPError(status: Int, body: String) -> String {
        switch status {
        case 400:
            "请求参数有问题。常见原因：模型不支持当前参数、模型名填错、endpoint 不是 chat/completions。服务返回：\(body)"
        case 401:
            "认证失败。请检查 API Key 是否复制完整、是否属于当前服务商、是否已过期。服务返回：\(body)"
        case 403:
            "没有权限访问这个模型或接口。请检查账户权限、地区限制、模型是否开通。服务返回：\(body)"
        case 404:
            "接口或模型不存在。请检查 endpoint 和 model 名称。服务返回：\(body)"
        case 429:
            "请求过快或额度不足。请稍后重试，或检查余额/免费额度/限速。服务返回：\(body)"
        default:
            body
        }
    }

    private static func readableErrorBody(from data: Data) -> String {
        guard !data.isEmpty else {
            return "无响应正文"
        }

        if
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let message = nestedErrorMessage(from: object)
        {
            return message
        }

        return String(data: data, encoding: .utf8) ?? "无法解析响应正文"
    }

    private static func nestedErrorMessage(from object: [String: Any]) -> String? {
        if let message = object["message"] as? String {
            return message
        }

        if
            let error = object["error"] as? [String: Any],
            let message = error["message"] as? String
        {
            return message
        }

        if let error = object["error"] as? String {
            return error
        }

        return nil
    }

    private static func temperature(for model: String, provider: TranslationProvider) -> Double? {
        if provider == .openAICompatible, model.lowercased().hasPrefix("gpt-5") {
            return nil
        }

        return 0.2
    }

    private static func normalizedOllamaChatEndpoint(_ rawValue: String) -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.hasSuffix("/api/chat") else {
            return trimmed
        }

        return trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/api/chat"
    }

    private static func normalizedLibreTranslateEndpoint(_ rawValue: String) -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.hasSuffix("/translate") else {
            return trimmed
        }

        return trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/translate"
    }

    private static func baiduLanguageCode(for code: String) -> String {
        switch code {
        case "auto":
            "auto"
        case "zh-CN":
            "zh"
        case "zh-TW":
            "cht"
        case "ja":
            "jp"
        case "ko":
            "kor"
        case "fr":
            "fra"
        case "es":
            "spa"
        default:
            code
        }
    }

    private static func md5Hex(_ value: String) -> String {
        Insecure.MD5
            .hash(data: Data(value.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    private static func formURLEncodedData(_ items: [URLQueryItem]) -> Data {
        var components = URLComponents()
        components.queryItems = items
        return Data((components.percentEncodedQuery ?? "").utf8)
    }

    private static func baiduWebSign(_ text: String) -> String {
        let gtk = "698452.139586235"
        var shortened = text
        let characters = Array(text)
        if characters.count > 30 {
            let middle = characters.count / 2
            shortened = String(characters.prefix(10))
                + String(characters[(middle - 5)..<(middle + 5)])
                + String(characters.suffix(10))
        }

        let parts = gtk.split(separator: ".").compactMap { UInt32($0) }
        let first = parts.first ?? 0
        let second = parts.dropFirst().first ?? 0
        var value = first

        for byte in Data(shortened.utf8) {
            value = baiduWebRL(value &+ UInt32(byte), "+-a^+6")
        }

        value = baiduWebRL(value, "+-3^+b+-f")
        value ^= second
        value %= 1_000_000
        return "\(value).\(value ^ first)"
    }

    private static func baiduWebRL(_ value: UInt32, _ rule: String) -> UInt32 {
        var result = value
        let characters = Array(rule)
        var index = 0

        while index < characters.count - 2 {
            let shiftCharacter = characters[index + 2]
            let scalar = shiftCharacter.unicodeScalars.first?.value ?? 48
            let shift = scalar >= 97 ? UInt32(scalar - 87) : UInt32(String(shiftCharacter)) ?? 0
            let shifted = characters[index + 1] == "+"
                ? result >> shift
                : result << shift

            result = characters[index] == "+"
                ? result &+ shifted
                : result ^ shifted
            index += 3
        }

        return result
    }

    private static func baiduWebRequestSign(_ items: [URLQueryItem]) -> String {
        let secret = "4f5f79cde39fe0517bda14f1c35f71b9368c4516ec2a9583249ac1a7092ae994"
        let body = items
            .filter { ($0.value ?? "").isEmpty == false }
            .sorted { $0.name < $1.name }
            .map { $0.name + ($0.value ?? "") }
            .joined() + secret
        let key = SymmetricKey(data: Data(secret.utf8))
        let signature = HMAC<SHA256>.authenticationCode(for: Data(body.utf8), using: key)
        return Data(signature).base64EncodedString()
    }

    private static func randomNumericString(length: Int) -> String {
        (0..<length)
            .map { _ in String(Int.random(in: 0...9)) }
            .joined()
    }
}

private struct ChatMessage: Codable, Sendable {
    let role: String
    let content: String
}

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let temperature: Double?
    let stream: Bool
}

private struct ChatCompletionResponse: Decodable {
    let choices: [Choice]

    struct Choice: Decodable {
        let message: ChatMessage
    }
}

private struct OllamaChatRequest: Encodable {
    let model: String
    let messages: [ChatMessage]
    let stream: Bool
    let options: OllamaOptions
}

private struct OllamaOptions: Encodable {
    let temperature: Double
}

private struct OllamaChatResponse: Decodable {
    let message: ChatMessage?
}

private struct MyMemoryResponse: Decodable {
    let responseData: ResponseData?
    let responseStatus: Int?
    let responseDetails: String?

    struct ResponseData: Decodable {
        let translatedText: String?
    }
}

private struct LibreTranslateRequest: Encodable {
    let q: String
    let source: String
    let target: String
    let format: String
    let api_key: String?
}

private struct LibreTranslateResponse: Decodable {
    let translatedText: String?
}

private struct BaiduTranslateResponse: Decodable {
    let trans_result: [TranslationResult]?
    let error_code: String?
    let error_msg: String?

    struct TranslationResult: Decodable {
        let src: String
        let dst: String
    }
}

private struct BaiduWebResponse: Decodable {
    let errno: Int
    let errmsg: String?
    let data: ResponseData?

    struct ResponseData: Decodable {
        let trans: [TranslationResult]?
        let dict: DictionaryResult?
    }

    struct TranslationResult: Decodable {
        let src: String?
        let dst: String
    }

    struct DictionaryResult: Decodable {
        let word_means: [String]?
    }
}

private extension String {
    var cleanedModelOutput: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
