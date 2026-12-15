import Foundation

public enum MobileErrorMessage {
    public static func key(for code: String) -> MobileStringKey {
        switch code {
        case "AUTH_REQUIRED", "AUTH_EXPIRED": return .sessionExpired
        case "NETWORK_REQUEST_FAILED", "NETWORK_RESPONSE_FAILED", "RTC_DISCONNECTED": return .networkError
        case "VOICE_UNSUPPORTED": return .unsupportedVoice
        case "LANGUAGE_PAIR_UNSUPPORTED": return .unsupportedPair
        case "SYSTEM_CAPTURE_UNAVAILABLE", "capture_unavailable": return .audioUnavailable
        case "AUDIO_PRIORITY_FAILED": return .audioPriorityFailed
        case "LITE_DAILY_LIMIT_REACHED": return .liteLimitReached
        case "LITE_USAGE_UNAVAILABLE": return .liteUsageUnavailable
        case "RUNTIME_UNAVAILABLE", "MEDIA_UNAVAILABLE": return .runtimeUnavailable
        default: return .failed
        }
    }
}
