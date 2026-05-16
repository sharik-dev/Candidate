import Foundation
import HuggingFace
import MLXLLM
import MLXLMCommon
import Tokenizers

private struct HuggingFaceDownloader: MLXLMCommon.Downloader {
    private let hubClient = HuggingFace.HubClient()

    func download(
        id: String,
        revision: String?,
        matching patterns: [String],
        useLatest: Bool,
        progressHandler: @Sendable @escaping (Progress) -> Void
    ) async throws -> URL {
        guard let repoID = HuggingFace.Repo.ID(rawValue: id) else {
            throw HuggingFaceDownloaderError.invalidRepositoryID(id)
        }

        return try await hubClient.downloadSnapshot(
            of: repoID,
            revision: revision ?? "main",
            matching: patterns,
            progressHandler: { @MainActor progress in
                progressHandler(progress)
            }
        )
    }
}

private struct HuggingFaceTokenizerLoader: MLXLMCommon.TokenizerLoader {
    func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
        let upstream = try await Tokenizers.AutoTokenizer.from(modelFolder: directory)
        return HuggingFaceTokenizerBridge(upstream)
    }
}

private struct HuggingFaceTokenizerBridge: MLXLMCommon.Tokenizer {
    private let upstream: any Tokenizers.Tokenizer

    init(_ upstream: any Tokenizers.Tokenizer) {
        self.upstream = upstream
    }

    func encode(text: String, addSpecialTokens: Bool) -> [Int] {
        upstream.encode(text: text, addSpecialTokens: addSpecialTokens)
    }

    func decode(tokenIds: [Int], skipSpecialTokens: Bool) -> String {
        upstream.decode(tokens: tokenIds, skipSpecialTokens: skipSpecialTokens)
    }

    func convertTokenToId(_ token: String) -> Int? {
        upstream.convertTokenToId(token)
    }

    func convertIdToToken(_ id: Int) -> String? {
        upstream.convertIdToToken(id)
    }

    var bosToken: String? { upstream.bosToken }
    var eosToken: String? { upstream.eosToken }
    var unknownToken: String? { upstream.unknownToken }

    func applyChatTemplate(
        messages: [[String: any Sendable]],
        tools: [[String: any Sendable]]?,
        additionalContext: [String: any Sendable]?
    ) throws -> [Int] {
        do {
            return try upstream.applyChatTemplate(
                messages: messages,
                tools: tools,
                additionalContext: additionalContext
            )
        } catch Tokenizers.TokenizerError.missingChatTemplate {
            throw MLXLMCommon.TokenizerError.missingChatTemplate
        }
    }
}

private enum HuggingFaceDownloaderError: LocalizedError {
    case invalidRepositoryID(String)

    var errorDescription: String? {
        switch self {
        case .invalidRepositoryID(let id):
            return "Invalid Hugging Face repository ID: '\(id)'."
        }
    }
}

/// On-device inference using mlx-swift-lm.
/// Models are downloaded once from Hugging Face and cached locally.
/// All inference runs on the Neural Engine / GPU -- no server required.
@MainActor
class LocalLLM: ObservableObject {
    static let shared = LocalLLM()
    private init() {}

    @Published var state: LLMState = .idle
    @Published var downloadProgress: Double = 0

    private var container: ModelContainer?

    // MARK: - State

    enum LLMState: Equatable {
        case idle
        case downloading
        case loading
        case ready
        case generating
        case error(String)

        var label: String {
            switch self {
            case .idle:             return "Non chargé"
            case .downloading:      return "Téléchargement..."
            case .loading:          return "Chargement..."
            case .ready:            return "Prêt"
            case .generating:       return "Génération..."
            case .error(let msg):   return msg
            }
        }

        var isReady: Bool {
            if case .ready = self { return true }
            return false
        }

        static func == (lhs: LLMState, rhs: LLMState) -> Bool {
            switch (lhs, rhs) {
            case (.idle, .idle), (.downloading, .downloading),
                 (.loading, .loading), (.ready, .ready), (.generating, .generating): return true
            case (.error(let a), .error(let b)): return a == b
            default: return false
            }
        }
    }

    // MARK: - Available models

    enum AvailableModel: String, CaseIterable, Identifiable {
        case qwen05b = "mlx-community/Qwen2.5-0.5B-Instruct-4bit"
        case qwen15b = "mlx-community/Qwen2.5-1.5B-Instruct-4bit"
        case gemma2b = "mlx-community/gemma-2-2b-it-4bit"

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .qwen05b: return "Qwen2.5 0.5B  —  rapide  (~350 Mo)"
            case .qwen15b: return "Qwen2.5 1.5B  —  équilibré  (~950 Mo)"
            case .gemma2b: return "Gemma 2 2B  —  puissant  (~1.5 Go)"
            }
        }

        var shortName: String {
            switch self {
            case .qwen05b: return "Qwen2.5 0.5B"
            case .qwen15b: return "Qwen2.5 1.5B"
            case .gemma2b: return "Gemma 2 2B"
            }
        }
    }

    // MARK: - Load

    func load(_ model: AvailableModel) async {
        state = .downloading
        downloadProgress = 0
        container = nil

        do {
            let config = ModelConfiguration(id: model.rawValue)
            let loaded = try await loadModelContainer(
                from: HuggingFaceDownloader(),
                using: HuggingFaceTokenizerLoader(),
                configuration: config
            ) { [weak self] progress in
                Task { @MainActor [weak self] in
                    self?.downloadProgress = progress.fractionCompleted
                    if progress.fractionCompleted >= 1 {
                        self?.state = .loading
                    }
                }
            }
            container = loaded
            state = .ready
        } catch {
            state = .error("Erreur : \(error.localizedDescription)")
        }
    }

    // MARK: - Streaming generation
    //
    // onText is called with the full decoded text so far.
    // Callers should assign (=), not append (+=).

    func generate(
        system: String,
        user: String,
        onText: @escaping @MainActor (String) -> Void
    ) async throws {
        guard let container else { throw LLMError.notLoaded }
        state = .generating
        defer { state = .ready }

        let session = ChatSession(
            container,
            instructions: system,
            generateParameters: GenerateParameters(maxTokens: 1024, temperature: 0.7)
        )

        var output = ""
        for try await chunk in session.streamResponse(to: user) {
            output += chunk
            onText(output)
        }

        onText(output)
    }

    enum LLMError: LocalizedError {
        case notLoaded
        var errorDescription: String? { "Chargez d'abord un modèle." }
    }
}
