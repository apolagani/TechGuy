import Foundation

/// Deterministic PRNG (SplitMix64). The whole demo world is generated from a
/// fixed seed so every run of the app — and every screenshot in the judges'
/// packet — shows identical data. Never use this for anything security-related.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func double01() -> Double {
        Double(next() >> 11) * (1.0 / 9_007_199_254_740_992.0)
    }

    mutating func int(in range: ClosedRange<Int>) -> Int {
        Int.random(in: range, using: &self)
    }

    mutating func bool(probability: Double = 0.5) -> Bool {
        double01() < probability
    }

    mutating func pick<T>(_ array: [T]) -> T {
        precondition(!array.isEmpty, "pick from empty array")
        return array[int(in: 0...(array.count - 1))]
    }

    mutating func pickMany<T>(_ array: [T], count: Int) -> [T] {
        Array(array.shuffled(using: &self).prefix(count))
    }

    /// Stable pseudo-UUID so entity IDs survive re-seeding.
    mutating func id(_ prefix: String) -> String {
        "\(prefix)-\(String(format: "%08x%08x", next() & 0xFFFFFFFF, next() & 0xFFFFFFFF))"
    }
}
