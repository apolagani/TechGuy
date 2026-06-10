import Foundation

/// Syntactic validation (PRD §8.1): is the input *shaped* correctly?
/// Each validator returns nil when valid, or a specific, actionable error
/// message. Semantic rules (does the input make sense in the real world?)
/// live in Semantic.swift. Tested in ValidationTests.
enum Validate {

    /// Pragmatic RFC 5322 subset — full RFC regexes reject real addresses
    /// and accept junk; this matches what mail providers actually issue.
    private static let emailRegex = try! NSRegularExpression(
        pattern: #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)+$"#
    )

    static func email(_ value: String) -> String? {
        let v = value.trimmingCharacters(in: .whitespaces)
        if v.isEmpty { return "Enter your school email address." }
        let range = NSRange(v.startIndex..., in: v)
        if emailRegex.firstMatch(in: v, range: range) == nil {
            return "That doesn't look like an email — check for a missing @ or domain."
        }
        return nil
    }

    /// Unicode letters plus hyphens/apostrophes/spaces, 2–50 characters.
    static func personName(_ value: String) -> String? {
        let v = value.trimmingCharacters(in: .whitespaces)
        if v.count < 2 { return "Names need at least 2 characters." }
        if v.count > 50 { return "Names are capped at 50 characters." }
        let allowed = v.unicodeScalars.allSatisfy { scalar in
            CharacterSet.letters.contains(scalar)
                || scalar == " " || scalar == "-" || scalar == "'" || scalar == "."
        }
        if !allowed { return "Use letters, spaces, hyphens, or apostrophes only." }
        return nil
    }

    /// Accepts common US formats; normalize with `e164` before storing.
    static func phone(_ value: String) -> String? {
        let digits = value.filter(\.isNumber)
        if digits.isEmpty { return "Enter a phone number." }
        if digits.count == 10 || (digits.count == 11 && digits.first == "1") { return nil }
        return "US numbers need 10 digits (or 11 starting with 1)."
    }

    static func e164(_ value: String) -> String? {
        let digits = value.filter(\.isNumber)
        if digits.count == 10 { return "+1\(digits)" }
        if digits.count == 11 && digits.first == "1" { return "+\(digits)" }
        return nil
    }

    static func password(_ value: String) -> String? {
        if value.count < 12 { return "Use at least 12 characters." }
        if !value.contains(where: \.isUppercase) { return "Add an uppercase letter." }
        if !value.contains(where: \.isLowercase) { return "Add a lowercase letter." }
        if !value.contains(where: \.isNumber) { return "Add a number." }
        if value.allSatisfy({ $0.isLetter || $0.isNumber }) { return "Add a symbol (like ! or #)." }
        return nil
    }

    static func bio(_ value: String) -> String? {
        if value.count > 280 { return "Bios are capped at 280 characters (\(value.count) now)." }
        return nil
    }
}
