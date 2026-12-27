import Foundation
import Network

/// The two one-way local connections to the Lightroom plugin.
final class PluginLink {
    private let host: NWEndpoint.Host = "127.0.0.1"
    private var commands: NWConnection?
    private var status: NWConnection?
    private var generation = 0
    private var buffer = Data()
    private(set) var module: String?
    var onChange: () -> Void = {}
    var onValue: (String, Double) -> Void = { _, _ in }

    var isInDevelop: Bool { module == "develop" }
    var isConnected: Bool { module != nil }

    func start() {
        generation += 1
        let current = generation
        buffer = Data()
        commands = open(port: 54801, generation: current)
        status = open(port: 54802, generation: current)
        receive(generation: current)
    }

    func nudge(_ binding: Binding, steps: Int) {
        guard isInDevelop else { return }
        let step = binding.step * Double(steps)
        let jpegStep = (binding.jpegStep ?? binding.step) * Double(steps)
        send("nudge \(binding.slider) \(step) \(jpegStep)")
    }

    /// Closes the history step now, so that Undo works straight after the key is released.
    func commit() { send("commit") }

    private func send(_ line: String) {
        commands?.send(content: Data((line + "\n").utf8), completion: .contentProcessed { _ in })
    }

    private func open(port: NWEndpoint.Port, generation: Int) -> NWConnection {
        let options = NWProtocolTCP.Options()
        options.noDelay = true
        let connection = NWConnection(host: host, port: port, using: NWParameters(tls: nil, tcp: options))
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .waiting, .failed: self?.restart(generation)
            default: break
            }
        }
        connection.start(queue: .main)
        return connection
    }

    private func restart(_ failed: Int) {
        guard failed == generation else { return }
        generation += 1
        commands?.cancel()
        status?.cancel()
        module = nil
        onChange()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.start() }
    }

    private func receive(generation: Int) {
        status?.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, ended, error in
            guard let self, generation == self.generation else { return }
            if let data { self.read(data) }
            if ended || error != nil { self.restart(generation) } else { self.receive(generation: generation) }
        }
    }

    private func read(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 10) {
            let words = String(decoding: buffer[buffer.startIndex..<end], as: UTF8.self).split(separator: " ").map(String.init)
            buffer.removeSubrange(buffer.startIndex...end)
            if words.count == 2, words[0] == "module" {
                module = words[1]
                onChange()
            } else if words.count == 3, words[0] == "value", let value = Double(words[2]) {
                onValue(words[1], value)
            }
        }
    }
}
