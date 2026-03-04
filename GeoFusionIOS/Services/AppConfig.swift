import Foundation

enum AppConfig {
    // Override with a local file path or remote URL string when needed.
    static let worldRegistryOverride: String? = nil
    static let chinaRegistryOverride: String? = nil

    static let worldRegistryBundlePath = "data/country-registry"
    static let chinaRegistryBundlePath = "data/prc-province-registry"

    static let worldFallbackBundlePath = "data/sample-country-registry"
    static let chinaFallbackBundlePath = "data/sample-prc-province-registry"

    static let progressStoreKey = "geo-fusion-progress-v1"
}
