import Foundation

struct Binding: Codable, Equatable {
    var key: String
    var slider: String
    var step: Double
    var jpegStep: Double?
}

struct Settings: Codable, Equatable {
    var bindings: [Binding]

    static let defaults = Settings(bindings: [
        Binding(key: "Q", slider: "Exposure", step: 0.1),
        Binding(key: "W", slider: "Contrast", step: 5),
        Binding(key: "E", slider: "Temperature", step: 100, jpegStep: 5),
        Binding(key: "R", slider: "Tint", step: 2),
        Binding(key: "A", slider: "Highlights", step: 5),
        Binding(key: "S", slider: "Shadows", step: 5),
        Binding(key: "D", slider: "Whites", step: 5),
        Binding(key: "F", slider: "Blacks", step: 5),
    ])

    static let sliders: Set<String> = ["Temperature", "Tint", "Exposure", "Contrast",
                                       "Highlights", "Shadows", "Whites", "Blacks"]

    /// Key positions, named after the US layout, so they do not move with the input language.
    static let keyCodes: [String: Int] = [
        "A": 0, "S": 1, "D": 2, "F": 3, "H": 4, "G": 5, "Z": 6, "X": 7, "C": 8, "V": 9, "B": 11,
        "Q": 12, "W": 13, "E": 14, "R": 15, "Y": 16, "T": 17, "1": 18, "2": 19, "3": 20, "4": 21,
        "6": 22, "5": 23, "=": 24, "9": 25, "7": 26, "-": 27, "8": 28, "0": 29, "]": 30, "O": 31,
        "U": 32, "[": 33, "I": 34, "P": 35, "L": 37, "J": 38, "'": 39, "K": 40, ";": 41, "\\": 42,
        ",": 43, "/": 44, "N": 45, "M": 46, ".": 47, "`": 50,
    ]

    struct Problem: LocalizedError {
        let errorDescription: String?
    }

    func byKeyCode() throws -> [Int: Binding] {
        var result: [Int: Binding] = [:]
        for binding in bindings {
            guard let code = Self.keyCodes[binding.key.uppercased()] else {
                throw Problem(errorDescription: "Unknown key \"\(binding.key)\".")
            }
            guard Self.sliders.contains(binding.slider) else {
                throw Problem(errorDescription: "Unknown slider \"\(binding.slider)\".")
            }
            guard binding.step.isFinite, binding.step != 0 else {
                throw Problem(errorDescription: "The step for \(binding.slider) must not be 0.")
            }
            guard result.updateValue(binding, forKey: code) == nil else {
                throw Problem(errorDescription: "The key \"\(binding.key)\" is used twice.")
            }
        }
        return result
    }

    static let fileURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Tone Keys/settings.json")

    static func load(from url: URL = fileURL) throws -> Settings {
        if !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(defaults).write(to: url)
        }
        return try JSONDecoder().decode(Settings.self, from: Data(contentsOf: url))
    }
}
