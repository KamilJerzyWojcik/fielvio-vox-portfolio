import Foundation

struct MobileReleaseConfiguration: Equatable {
    enum Edition: String { case full, lite }
    let edition: Edition
    let fullVersionURL: URL?

    init(edition: Edition = .full, fullVersionURL: URL? = nil) {
        self.edition = edition
        self.fullVersionURL = fullVersionURL
    }

    init(info: [String: Any]) throws {
        let rawEdition = (info["CaptionVoxEdition"] as? String) ?? "full"
        guard let edition = Edition(rawValue: rawEdition) else {
            throw RuntimeFailure(code: "INVALID_RELEASE_CONFIGURATION")
        }
        self.edition = edition
        let rawURL = (info["CaptionVoxFullVersionURL"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if rawURL.isEmpty { fullVersionURL = nil }
        else {
            guard let url = URL(string: rawURL), url.scheme == "https", let host = url.host, !host.isEmpty,
                  url.user == nil, url.password == nil else {
                throw RuntimeFailure(code: "INVALID_RELEASE_CONFIGURATION")
            }
            fullVersionURL = url
        }
    }
}
