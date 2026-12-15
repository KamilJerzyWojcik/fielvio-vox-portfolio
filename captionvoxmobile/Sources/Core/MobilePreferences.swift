import Foundation

/// User choices only. Authentication and session contents never enter this store.
public struct MobilePreferences: Codable, Equatable, Sendable {
    public static let currentAudioConsentVersion = 1
    public var audioConsentVersion = 0
    public var mode: LiveMode = .translatedCaptions
    public var source = "en"
    public var target = "pl"
    public var voice = "sol"
    public var captionFontSize = 24.0
    public var captionBackgroundOpacity = 0.82
    public var lectorVolume = 1.0

    public init() {}
    private enum CodingKeys: String, CodingKey {
        case mode, source, target, voice, captionFontSize, captionBackgroundOpacity, lectorVolume, audioConsentVersion
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        mode = (try? values.decode(LiveMode.self, forKey: .mode)) ?? .translatedCaptions
        source = (try? values.decode(String.self, forKey: .source)) ?? "en"
        target = (try? values.decode(String.self, forKey: .target)) ?? "pl"
        voice = (try? values.decode(String.self, forKey: .voice)) ?? "sol"
        captionFontSize = (try? values.decode(Double.self, forKey: .captionFontSize)) ?? 24
        captionBackgroundOpacity = (try? values.decode(Double.self, forKey: .captionBackgroundOpacity)) ?? 0.82
        lectorVolume = (try? values.decode(Double.self, forKey: .lectorVolume)) ?? 1
        audioConsentVersion = (try? values.decode(Int.self, forKey: .audioConsentVersion)) ?? 0
    }

    public var selection: LiveSelection {
        LiveSelection(mode: mode, source: source, target: mode == .captions ? nil : target)
    }
    public func targetCodes(codes: Set<String>) -> Set<String> {
        guard mode != .captions else { return [] }
        return codes.subtracting([source])
    }
    public mutating func normalize(codes: Set<String>, anchor: String) {
        if !codes.contains(source) {
            if mode == .captions { source = "auto" }
            else if source != "auto", target == anchor {
                source = Self.preferredLanguage(in: codes.subtracting([anchor]), fallback: anchor)
            } else { source = anchor }
        }
        // Original captions keep a dormant target, which must also survive a
        // product-language migration before it is selected again.
        let allowed = mode == .captions ? codes : targetCodes(codes: codes)
        if !allowed.contains(target) {
            target = mode != .captions && source != anchor && allowed.contains(anchor) ? anchor : Self.preferredLanguage(in: allowed, fallback: anchor)
        }
        if voice.isEmpty { voice = "sol" }
        captionFontSize = Self.bounded(captionFontSize, within: 18...44, fallback: 24).rounded()
        captionBackgroundOpacity = Self.bounded(captionBackgroundOpacity, within: 0.2...1, fallback: 0.82)
        lectorVolume = Self.bounded(lectorVolume, within: 0...1, fallback: 1)
    }
    public mutating func selectMode(_ value: LiveMode, codes: Set<String>, anchor: String) {
        mode = value
        normalize(codes: codes, anchor: anchor)
    }
    public mutating func selectSource(_ value: String, codes: Set<String>, anchor: String) {
        guard codes.contains(value) || (mode == .captions && value == "auto") else { return }
        source = value
        normalize(codes: codes, anchor: anchor)
    }
    public mutating func selectTarget(_ value: String, codes: Set<String>, anchor: String) {
        guard targetCodes(codes: codes).contains(value) else { return }
        target = value
    }
    public mutating func swapLanguages(codes: Set<String>, anchor: String) {
        guard mode != .captions, (try? selection.validate(codes: codes)) != nil else { return }
        let previousSource = source; source = target; target = previousSource
    }
    private static func preferredLanguage(in codes: Set<String>, fallback: String) -> String {
        codes.contains("pl") ? "pl" : (codes.sorted().first ?? fallback)
    }
    private static func bounded(_ value: Double, within range: ClosedRange<Double>, fallback: Double) -> Double {
        value.isFinite ? min(range.upperBound, max(range.lowerBound, value)) : fallback
    }
}

public struct MobilePreferenceStore {
    private let defaults: UserDefaults
    private let key = "CaptionVoxMobile.preferences.v1"
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }
    public func load() -> MobilePreferences {
        guard let data = defaults.data(forKey: key), let value = try? JSONDecoder().decode(MobilePreferences.self, from: data) else { return MobilePreferences() }
        return value
    }
    public func save(_ preferences: MobilePreferences) {
        if let data = try? JSONEncoder().encode(preferences) { defaults.set(data, forKey: key) }
    }
}
