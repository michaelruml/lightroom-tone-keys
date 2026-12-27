import Foundation

enum KeyInput {
    case down(code: Int, shift: Bool, otherModifiers: Bool)
    case up(code: Int)
}

enum KeyOutput: Equatable {
    case tap(code: Int, shift: Bool)
    case nudge(code: Int, steps: Int)
    case finishedNudging
}

struct KeyDecision: Equatable {
    var swallow: Bool
    var outputs: [KeyOutput] = []
    static let pass = KeyDecision(swallow: false)
}

/// Turns raw key events into slider nudges, and hands quick taps back to Lightroom.
struct KeyLogic {
    static let up = 126
    static let down = 125
    static let shiftMultiplier = 4
    static let longestTap: TimeInterval = 0.4

    private struct Held {
        let code: Int
        let shift: Bool
        let since: TimeInterval
        var finished = false
        var nudged = false
    }

    var boundCodes: Set<Int>
    private var held: Held?
    private var swallowedDowns: Set<Int> = []

    init(boundCodes: Set<Int>) { self.boundCodes = boundCodes }

    var heldCode: Int? { held?.code }

    mutating func reset() {
        held = nil
        swallowedDowns = []
    }

    /// `isActive` is asked only when a bound key goes down, because answering it means querying Lightroom.
    mutating func handle(_ input: KeyInput, at now: TimeInterval, isActive: () -> Bool) -> KeyDecision {
        switch input {
        case let .down(code, shift, otherModifiers):
            return keyDown(code, shift: shift, otherModifiers: otherModifiers, now: now, isActive: isActive)
        case let .up(code):
            return keyUp(code, now: now)
        }
    }

    private mutating func keyDown(_ code: Int, shift: Bool, otherModifiers: Bool, now: TimeInterval,
                                  isActive: () -> Bool) -> KeyDecision {
        let isArrow = code == Self.up || code == Self.down
        if isArrow, let current = held, !otherModifiers {
            held?.finished = true
            held?.nudged = true
            swallowedDowns.insert(code)
            let size = shift ? Self.shiftMultiplier : 1
            return KeyDecision(swallow: true, outputs: [.nudge(code: current.code, steps: code == Self.up ? size : -size)])
        }
        // Also covers an arrow still repeating after its letter was released, which would change photo.
        if swallowedDowns.contains(code) { return KeyDecision(swallow: true) }

        let earlierTap = finishTap(now: now)
        guard boundCodes.contains(code), !otherModifiers, isActive() else {
            return KeyDecision(swallow: false, outputs: earlierTap)
        }
        held = Held(code: code, shift: shift, since: now)
        swallowedDowns.insert(code)
        return KeyDecision(swallow: true, outputs: earlierTap)
    }

    private mutating func keyUp(_ code: Int, now: TimeInterval) -> KeyDecision {
        guard swallowedDowns.remove(code) != nil else { return .pass }
        guard let current = held, current.code == code else { return KeyDecision(swallow: true) }
        let outputs = current.nudged ? [.finishedNudging] : finishTap(now: now)
        held = nil
        return KeyDecision(swallow: true, outputs: outputs)
    }

    private mutating func finishTap(now: TimeInterval) -> [KeyOutput] {
        guard let current = held, !current.finished else { return [] }
        held?.finished = true
        guard now - current.since <= Self.longestTap else { return [] }
        return [.tap(code: current.code, shift: current.shift)]
    }
}
