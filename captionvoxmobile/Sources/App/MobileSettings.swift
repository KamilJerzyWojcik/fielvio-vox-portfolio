import Foundation

/// Owns persisted choices. The facade owns selection locks; MobileLiveSession owns audio effects.
@MainActor
final class MobileSettings {
    private let store: MobilePreferenceStore
    private let codes: Set<String>
    private let anchor: String
    private var preferences: MobilePreferences

    var snapshot: MobilePreferences { preferences }
    var onChange: ((MobilePreferences) -> Void)?

    init(store: MobilePreferenceStore, codes: Set<String>, anchor: String) {
        self.store = store; self.codes = codes; self.anchor = anchor
        let saved = store.load()
        preferences = saved
        preferences.normalize(codes: codes, anchor: anchor)
        if preferences != saved { store.save(preferences) }
    }

    func selectMode(_ value: LiveMode) {
        update { $0.selectMode(value, codes: codes, anchor: anchor) }
    }

    func selectSource(_ value: String) {
        update { $0.selectSource(value, codes: codes, anchor: anchor) }
    }

    func selectTarget(_ value: String) {
        update { $0.selectTarget(value, codes: codes, anchor: anchor) }
    }

    func swapLanguages() {
        update { $0.swapLanguages(codes: codes, anchor: anchor) }
    }

    func selectVoice(_ value: String, allowedVoices: [String]) {
        guard allowedVoices.contains(value) else { return }
        update { $0.voice = value }
    }

    func setCaptionFontSize(_ value: Double) {
        guard value.isFinite else { return }
        update { $0.captionFontSize = value }
    }

    func setCaptionBackgroundOpacity(_ value: Double) {
        guard value.isFinite else { return }
        update { $0.captionBackgroundOpacity = value }
    }

    func setLectorVolume(_ value: Double) {
        guard value.isFinite else { return }
        update { $0.lectorVolume = value }
    }

    func setAudioConsent(_ allowed: Bool) {
        update { $0.audioConsentVersion = allowed ? MobilePreferences.currentAudioConsentVersion : 0 }
    }

    private func update(_ mutation: (inout MobilePreferences) -> Void) {
        var updated = preferences
        mutation(&updated)
        updated.normalize(codes: codes, anchor: anchor)
        guard updated != preferences else { return }
        preferences = updated
        store.save(updated)
        onChange?(updated)
    }
}
