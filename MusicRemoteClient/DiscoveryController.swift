import Foundation
import Combine
import Darwin

struct RemoteServer: Identifiable, Equatable {
    let id: String
    let name: String
    let address: String
    let port: Int

    var url: String {
        "http://\(address):\(port)"
    }
}

final class DiscoveryController: NSObject,
    ObservableObject,
    NetServiceBrowserDelegate,
    NetServiceDelegate {

    @Published private(set) var servers: [RemoteServer] = []
    @Published private(set) var searching = false
    @Published private(set) var status = "未検索"

    private let browser = NetServiceBrowser()
    private var services: [NetService] = []

    override init() {
        super.init()
        browser.delegate = self
    }

    func start() {
        stop()

        servers.removeAll()
        searching = true
        status = "サーバーを検索中..."

        browser.searchForServices(
            ofType: "_musicremote._tcp.",
            inDomain: "local."
        )
    }

    func stop() {
        browser.stop()

        for service in services {
            service.stop()
            service.delegate = nil
        }

        services.removeAll()
        searching = false
        status = "検索停止"
    }

    private func serviceID(_ service: NetService) -> String {
        "\(service.name).\(service.type)\(service.domain)"
    }

    func netServiceBrowser(
        _ browser: NetServiceBrowser,
        didFind service: NetService,
        moreComing: Bool
    ) {
        services.append(service)
        service.delegate = self
        service.resolve(withTimeout: 5)
    }

    func netServiceBrowser(
        _ browser: NetServiceBrowser,
        didRemove service: NetService,
        moreComing: Bool
    ) {
        let id = serviceID(service)

        servers.removeAll { $0.id == id }

        services.removeAll {
            if serviceID($0) == id {
                $0.stop()
                $0.delegate = nil
                return true
            }
            return false
        }

        status = servers.isEmpty
            ? "サーバーを検索中..."
            : "\(servers.count)台のサーバーを検出"
    }

    func netServiceDidResolveAddress(
        _ sender: NetService
    ) {
        guard services.contains(where: { $0 === sender }),
              let addresses = sender.addresses else {
            return
        }

        for data in addresses {

            guard data.count >= MemoryLayout<sockaddr_in>.size
            else { continue }

            var address = sockaddr_in()

            _ = withUnsafeMutableBytes(of: &address) {
                data.copyBytes(to: $0)
            }

            guard Int32(address.sin_family) == AF_INET
            else { continue }

            var buffer = [CChar](
                repeating: 0,
                count: Int(INET_ADDRSTRLEN)
            )

            guard inet_ntop(
                AF_INET,
                &address.sin_addr,
                &buffer,
                socklen_t(INET_ADDRSTRLEN)
            ) != nil else {
                continue
            }

            let ip = String(cString: buffer)

            let server = RemoteServer(
                id: serviceID(sender),
                name: sender.name,
                address: ip,
                port: sender.port
            )

            servers.removeAll { $0.id == server.id }
            servers.append(server)

            status = "\(servers.count)台のサーバーを検出"
            return
        }
    }

    func netService(
        _ sender: NetService,
        didNotResolve errorDict: [String: NSNumber]
    ) {
        if servers.isEmpty {
            status = "サーバーのアドレス取得に失敗"
        }
    }

    func netServiceBrowser(
        _ browser: NetServiceBrowser,
        didNotSearch errorDict: [String: NSNumber]
    ) {
        searching = false
        status = "検索に失敗しました"
    }

    func netServiceBrowserDidStopSearch(
        _ browser: NetServiceBrowser
    ) {
        searching = false
    }
}
