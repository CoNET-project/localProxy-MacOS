import Foundation
import Network

final class DirectTCP {
    private let connection: NWConnection
    private let queue = DispatchQueue(label: "direct.tcp.outbound")

    init(host: String, port: UInt16) {
        let nwHost = NWEndpoint.Host(host)
        let nwPort = NWEndpoint.Port(rawValue: port)!
        self.connection = NWConnection(host: nwHost, port: nwPort, using: .tcp)
    }

    func start(
        onReady: @escaping () -> Void,
        onReceive: @escaping (Data) -> Void,
        onFailed: @escaping (Error) -> Void,
        onStop: @escaping () -> Void
    ) {
        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                onReady()
                self.receiveLoop(onReceive: onReceive, onFailed: onFailed, onStop: onStop)
            case .failed(let err):
                onFailed(err)
            case .cancelled:
                onStop()
            default:
                break
            }
        }
        connection.start(queue: queue)
    }

    private func receiveLoop(
        onReceive: @escaping (Data) -> Void,
        onFailed: @escaping (Error) -> Void,
        onStop: @escaping () -> Void
    ) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, err in
            if let err = err {
                onFailed(err)
                return
            }
            if let data = data, !data.isEmpty {
                onReceive(data)
            }
            if isComplete {
                onStop()
                return
            }
            self.receiveLoop(onReceive: onReceive, onFailed: onFailed, onStop: onStop)
        }
    }

    func send(_ data: Data, completion: ((NWError?) -> Void)? = nil) {
        connection.send(content: data, completion: .contentProcessed { err in
            completion?(err)
        })
    }

    func cancel() {
        connection.cancel()
    }
}
