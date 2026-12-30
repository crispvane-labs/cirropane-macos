import Foundation

struct HelpDocument: Sendable {
    let id: String
    let title: String
    let body: String
}

enum BooleanSearchEngine {
    private static let maxQueryLength = 256

    private enum Token {
        case lparen
        case rparen
        case and
        case or
        case not
        case near(Int)
        case fieldSection(String)
        case phrase(String)
        case term(String)
        case invalid
    }

    private struct EvalContext {
        let sectionId: String
        let titleLower: String
        let normalizedText: String
        let words: [String]
        let searchableWords: [String]
    }

    private static func wildcardMatch(pattern: [Character], word: [Character]) -> Bool {
        var p = 0
        var w = 0
        var starAt = -1
        var resumeAt = 0

        while w < word.count {
            if p < pattern.count && pattern[p] == "*" {
                starAt = p
                resumeAt = w
                p += 1
            } else if p < pattern.count && (pattern[p] == word[w] || pattern[p] == "?" || pattern[p] == "#") {
                p += 1
                w += 1
            } else if starAt >= 0 {
                resumeAt += 1
                w = resumeAt
                p = starAt + 1
            } else {
                return false
            }
        }
        while p < pattern.count && pattern[p] == "*" {
            p += 1
        }
        return p == pattern.count
    }

    private static func splitWords(_ text: String, keepWildcards: Bool = false) -> [String] {
        var words: [String] = []
        var current = ""
        for ch in text.lowercased() {
            let isWordChar = ch.isLetter || ch.isNumber || ch == "_" || ch == "-"
                || (keepWildcards && (ch == "*" || ch == "?" || ch == "#"))
            if isWordChar {
                current.append(ch)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            words.append(current)
        }
        return words
    }

    private static func expandHyphenated(_ words: [String]) -> [String] {
        var set = Set(words)
        for word in words {
            let parts = word.split(separator: "-").prefix(8).map(String.init)
            guard parts.count > 1 else { continue }
            for i in 0..<parts.count {
                for j in (i + 1)...parts.count {
                    set.insert(parts[i..<j].joined(separator: "-"))
                }
            }
        }
        return Array(set)
    }

    private static func tokenize(_ rawQuery: String) -> [Token] {
        let trimmed = String(rawQuery.prefix(maxQueryLength))
            .replacingOccurrences(of: "\u{201C}", with: "\"")
            .replacingOccurrences(of: "\u{201D}", with: "\"")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let chars = Array(trimmed)
        var tokens: [Token] = []
        var i = 0

        while i < chars.count {
            let ch = chars[i]
            if ch.isWhitespace {
                i += 1
                continue
            }
            if ch == "(" {
                tokens.append(.lparen)
                i += 1
                continue
            }
            if ch == ")" {
                tokens.append(.rparen)
                i += 1
                continue
            }
            if ch == "\"" {
                var end = i + 1
                while end < chars.count && chars[end] != "\"" {
                    end += 1
                }
                if end >= chars.count {
                    tokens.append(.invalid)
                    break
                }
                let phrase = String(chars[(i + 1)..<end])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                    .split(whereSeparator: \.isWhitespace)
                    .joined(separator: " ")
                tokens.append(phrase.isEmpty ? .invalid : .phrase(phrase))
                i = end + 1
                continue
            }
            if ch == "-" && i + 1 < chars.count && !chars[i + 1].isWhitespace && chars[i + 1] != ")" {
                tokens.append(.not)
                i += 1
                continue
            }

            var end = i
            while end < chars.count && !chars[end].isWhitespace && chars[end] != "(" && chars[end] != ")" && chars[end] != "\"" {
                end += 1
            }
            let rawWord = String(chars[i..<end])
            let upper = rawWord.uppercased()

            if upper == "AND" {
                tokens.append(.and)
            } else if upper == "OR" {
                tokens.append(.or)
            } else if upper == "NOT" {
                tokens.append(.not)
            } else if (upper.hasPrefix("NEAR/") || upper.hasPrefix("W/")),
                      let distStr = rawWord.split(separator: "/").last,
                      let dist = Int(distStr), dist >= 0 {
                tokens.append(.near(min(dist, 50)))
            } else if rawWord.lowercased().hasPrefix("section:") && rawWord.count > 8 {
                tokens.append(.fieldSection(String(rawWord.dropFirst(8)).lowercased()))
            } else {
                tokens.append(.term(rawWord.lowercased()))
            }

            i = end
        }
        return tokens
    }

    private static func findSequence(_ patterns: [String], in words: [String]) -> [(start: Int, end: Int)] {
        guard !patterns.isEmpty, patterns.count <= words.count else { return [] }
        let patChars = patterns.map { Array($0) }
        var hits: [(Int, Int)] = []
        for start in 0...(words.count - patterns.count) {
            var ok = true
            for offset in 0..<patterns.count {
                if !wildcardMatch(pattern: patChars[offset], word: Array(words[start + offset])) {
                    ok = false
                    break
                }
            }
            if ok {
                hits.append((start, start + patterns.count - 1))
            }
        }
        return hits
    }

    private static func matchTerm(_ term: String, ctx: EvalContext) -> Bool {
        if !term.contains("*") && !term.contains("?") && !term.contains("#") {
            return ctx.normalizedText.contains(term)
        }
        let patterns = splitWords(term, keepWildcards: true)
        if patterns.count == 1 {
            let patChars = Array(patterns[0])
            return ctx.searchableWords.contains { wildcardMatch(pattern: patChars, word: Array($0)) }
        }
        return !findSequence(patterns, in: ctx.words).isEmpty
    }

    private static func matchProximity(left: String, right: String, maxDistance: Int, words: [String]) -> Bool {
        let lp = splitWords(left, keepWildcards: true)
        let rp = splitWords(right, keepWildcards: true)
        guard !lp.isEmpty, !rp.isEmpty else { return false }
        let leftHits = findSequence(lp, in: words)
        let rightHits = findSequence(rp, in: words)
        return leftHits.contains { l in
            rightHits.contains { r in
                max(r.start - l.end, l.start - r.end) - 1 <= maxDistance
            }
        }
    }

    static func compileMatcher(for rawQuery: String) -> @Sendable (HelpDocument) -> Bool {
        let tokens = tokenize(rawQuery)
        if tokens.isEmpty {
            return { _ in true }
        }

        var invalid = tokens.contains { if case .invalid = $0 { return true }; return false }
        let hasOperand = tokens.contains {
            switch $0 {
            case .term, .phrase, .fieldSection: return true
            default: return false
            }
        }
        if !hasOperand {
            return { _ in false }
        }

        var pos = 0
        func peek() -> Token? { pos < tokens.count ? tokens[pos] : nil }
        @discardableResult func consume() -> Token? {
            guard pos < tokens.count else { return nil }
            let t = tokens[pos]
            pos += 1
            return t
        }

        typealias EvalFn = @Sendable (EvalContext) -> Bool

        func parseOr() -> EvalFn {
            var left = parseAnd()
            while case .or = peek() {
                consume()
                guard let next = peek() else { invalid = true; return { _ in false } }
                if case .or = next { invalid = true; return { _ in false } }
                if case .rparen = next { invalid = true; return { _ in false } }
                let right = parseAnd()
                let prev = left
                left = { ctx in prev(ctx) || right(ctx) }
            }
            return left
        }

        func parseAnd() -> EvalFn {
            var left = parseNot()
            while let tok = peek() {
                if case .or = tok { break }
                if case .rparen = tok { break }
                if case .and = tok {
                    consume()
                    guard let next = peek() else { invalid = true; return { _ in false } }
                    if case .and = next { invalid = true; return { _ in false } }
                    if case .or = next { invalid = true; return { _ in false } }
                    if case .rparen = next { invalid = true; return { _ in false } }
                }
                let right = parseNot()
                let prev = left
                left = { ctx in prev(ctx) && right(ctx) }
            }
            return left
        }

        func parseNot() -> EvalFn {
            if case .not = peek() {
                consume()
                guard let next = peek() else { invalid = true; return { _ in false } }
                if case .and = next { invalid = true; return { _ in false } }
                if case .or = next { invalid = true; return { _ in false } }
                if case .rparen = next { invalid = true; return { _ in false } }
                let operand = parseNot()
                return { ctx in !operand(ctx) }
            }
            return parsePrimary()
        }

        func parsePrimary() -> EvalFn {
            guard let tok = peek() else {
                invalid = true
                return { _ in false }
            }
            switch tok {
            case .lparen:
                consume()
                guard let next = peek() else { invalid = true; return { _ in false } }
                if case .rparen = next { invalid = true; return { _ in false } }
                let inner = parseOr()
                if case .rparen = peek() {
                    consume()
                } else {
                    invalid = true
                }
                return inner

            case .fieldSection(let slug):
                consume()
                return { ctx in ctx.sectionId.contains(slug) || ctx.titleLower.contains(slug) }

            case .term(let val), .phrase(let val):
                let isPhrase: Bool
                if case .phrase = tok { isPhrase = true } else { isPhrase = false }
                consume()
                if case .near(let dist) = peek() {
                    consume()
                    if let rightTok = peek() {
                        switch rightTok {
                        case .term(let rval), .phrase(let rval):
                            consume()
                            return { ctx in matchProximity(left: val, right: rval, maxDistance: dist, words: ctx.words) }
                        default:
                            break
                        }
                    }
                    invalid = true
                    return { _ in false }
                }
                if isPhrase {
                    return { ctx in ctx.normalizedText.contains(val) }
                } else {
                    return { ctx in matchTerm(val, ctx: ctx) }
                }

            default:
                invalid = true
                consume()
                return { _ in false }
            }
        }

        let evaluator = parseOr()
        if pos != tokens.count || invalid {
            return { _ in false }
        }

        return { doc in
            let combined = "\(doc.title)\n\(doc.body)"
                .lowercased()
                .split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
            let words = splitWords(combined)
            let ctx = EvalContext(
                sectionId: doc.id.lowercased(),
                titleLower: doc.title.lowercased(),
                normalizedText: combined,
                words: words,
                searchableWords: expandHyphenated(words)
            )
            return evaluator(ctx)
        }
    }
}
