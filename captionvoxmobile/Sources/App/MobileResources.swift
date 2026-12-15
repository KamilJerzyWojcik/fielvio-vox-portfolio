import Foundation

struct LanguageRegistry: Decodable {
    struct Language: Decodable, Identifiable { let code: String; let nativeName: String; var id: String { code } }
    let translationAnchor: String
    let languages: [Language]
}
struct PromptCatalog: Decodable {
    struct Defaults: Decodable { let model: String; let voice: String; let voiceStyle: String }
    struct Input: Decodable { let sampleRate: Int; let frameMs: Int; let maximumInputSeconds: Double; let maximumInputAgeSeconds: Double }
    struct Spec: Decodable {
        let mode: String; let sourceLanguage: String; let targetLanguage: String?; let voiceStyle: String
        let prompt: String; let baseInstructions: String
        let initialItems: [JSONValue]; let configuration: [String: JSONValue]
    }
    let defaults: Defaults; let input: Input; let specs: [Spec]

    func spec(_ selection: LiveSelection) throws -> Spec {
        guard let result = specs.first(where: {
            $0.mode == selection.mode.rawValue && $0.sourceLanguage == selection.source &&
                $0.targetLanguage == selection.target && $0.voiceStyle == defaults.voiceStyle
        }) else { throw MobileFailure.unsupportedPair }
        return result
    }
}
enum MobileResources {
    static func read<T: Decodable>(_ name: String, as: T.Type) throws -> T {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Generated") else { throw RuntimeFailure(code: "RESOURCE_MISSING") }
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }
}
