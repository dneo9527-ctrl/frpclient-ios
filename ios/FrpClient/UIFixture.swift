#if DEBUG && targetEnvironment(simulator)
import Foundation

/// Opt-in UI acceptance environment. Release builds contain none of these
/// symbols or launch-argument routes. No Keychain, real endpoints or location
/// session is used; the default form remains blank.
enum FrpcUIFixture {
    static func makeController() -> FrpcController {
        let suiteName = "com.doc.frpclient.ui-acceptance"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(false, forKey: FrpcController.backgroundPreferenceKey)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FixtureOfflineProtocol.self]
        config.urlCache = nil
        config.httpShouldSetCookies = false
        return FrpcController(runtime: FixtureRuntime(), store: FixtureStore(),
                              defaults: defaults, probeSession: URLSession(configuration: config),
                              monitorNetwork: false)
    }
}

private final class FixtureStore: ConfigStore {
    private var value: String?
    private var recovery: String?
    func load() throws -> String? { value }
    func save(_ value: String) throws { self.value = value }
    func loadRecovery() throws -> String? { recovery }
    func saveRecovery(_ value: String) throws { recovery = value }
}

private final class FixtureRuntime: FrpRuntime {
    var version: String { "0.72.0" }
    var isRunning: Bool { false }
    var isStopping: Bool { false }
    var lastError: String { "" }
    func configInfo(_ text: String) throws -> ConfigInfo {
        guard text == FrpcController.sampleConfig else { throw ConfigStoreError.invalidData }
        return ConfigInfo(serverAddr: "", serverPort: 7000, token: "", secretKey: "",
                          visitorName: "ollama-visitor-ios", serverName: "ollama",
                          bindAddr: "127.0.0.1", bindPort: 11434,
                          testURL: "http://127.0.0.1:11434/api/tags", tlsVerified: false,
                          useSystemCA: false, trustedCaFile: "", serverUser: "", customConfig: false)
    }
    func buildConfig(_ json: String) throws -> String { throw ConfigStoreError.invalidData }
    func start(_ text: String) throws { throw ConfigStoreError.invalidData }
    func stop() {}
    func setLogHandler(_ handler: @escaping (String) -> Void) {}
}

private final class FixtureOfflineProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}
}
#endif
