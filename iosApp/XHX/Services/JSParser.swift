import Foundation

/// Best-effort YouTube player-JS parser for signature ("s") and throttle ("n")
/// decryption. Clients like ANDROID_VR/IOS usually return direct URLs, so this is
/// a fallback; on any parse failure it returns the input unchanged instead of
/// crashing.
enum JSParser {

    static let playerJSRegex = try! NSRegularExpression(
        pattern: #"\"(/s/player/[A-Za-z0-9_\-./]+/player_ias[^\"\\]*\.js)\""#)

    static func findPlayerJS(_ html: String) -> String? {
        let range = NSRange(html.startIndex..., in: html)
        if let m = playerJSRegex.firstMatch(in: html, range: range),
           let r = Range(m.range(at: 1), in: html) {
            return String(html[r])
        }
        // fallback: look for base.js
        if let r = html.range(of: #"/s/player/[A-Za-z0-9_\-./]+/base.js"#, options: .regularExpression) {
            return String(html[r])
        }
        return nil
    }

    // MARK: Signature

    /// Returns a function that decodes a signature for the given player JS.
    static func signatureTransform(_ js: String) -> (String) -> String {
        guard let (name, body) = findSignatureFunction(js) else { return { $0 } }
        let ops = parseOps(body, js: js)
        guard !ops.isEmpty else { return { $0 } }
        return { sig in applyOps(ops, to: Array(sig)).map { String($0) }.joined() }
    }

    private static func findSignatureFunction(_ js: String) -> (String, String)? {
        // Pattern: .set("signature",encodeURIComponent(NAME(...))) or .set("signature",NAME(...
        let patterns = [
            #"\.set\(\s*[\"']signature[\"']\s*,\s*(?:encodeURIComponent\()?([A-Za-z0-9_$]+)\("#,
            #"\bsignature\s*,\s*(?:encodeURIComponent\()?([A-Za-z0-9_$]+)\("#,
        ]
        for p in patterns {
            if let re = try? NSRegularExpression(pattern: p),
               let m = re.firstMatch(in: js, range: NSRange(js.startIndex..., in: js)),
               let r = Range(m.range(at: 1), in: js) {
                let name = String(js[r])
                if let body = functionBody(js, name: name) { return (name, body) }
            }
        }
        return nil
    }

    private static func functionBody(_ js: String, name: String) -> String? {
        let escaped = NSRegularExpression.escapedPattern(for: name)
        let patterns = [
            "\\b\(escaped)\\s*=\\s*function\\s*\\([^)]*\\)\\s*\\{",
            "function\\s+\(escaped)\\s*\\([^)]*\\)\\s*\\{",
        ]
        for p in patterns {
            guard let re = try? NSRegularExpression(pattern: p),
                  let m = re.firstMatch(in: js, range: NSRange(js.startIndex..., in: js)),
                  let start = Range(m.range, in: js) else { continue }
            // brace matching
            var depth = 0
            var i = start.upperBound
            let begin = i
            while i < js.endIndex {
                let ch = js[i]
                if ch == "{" { depth += 1 }
                else if ch == "}" { depth -= 1; if depth == 0 { return String(js[begin..<i]) } }
                i = js.index(after: i)
            }
        }
        return nil
    }

    enum Op { case reverse; case drop(Int); case keep(Int); case swap(Int) }

    private static func parseOps(_ body: String, js: String) -> [Op] {
        var ops: [Op] = []
        // helper object calls: OBJ.method(arg, N)  -> resolve through the helper map
        let helperMethods = parseHelperMap(js)

        // tokens in order
        let tokenRe = try? NSRegularExpression(pattern: #"([A-Za-z0-9_$]+)\.([A-Za-z0-9_$]+)\(([^)]*)\)"#)
        if let tokenRe = tokenRe {
            let range = NSRange(body.startIndex..., in: body)
            tokenRe.enumerateMatches(in: body, range: range) { m, _, _ in
                guard let m = m,
                      let objR = Range(m.range(at: 1), in: body),
                      let methR = Range(m.range(at: 2), in: body),
                      let argsR = Range(m.range(at: 3), in: body) else { return }
                let obj = String(body[objR])
                let meth = String(body[methR])
                let args = String(body[argsR])
                let nums = args.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                if let mapped = helperMethods["\(obj).\(meth)"] {
                    switch mapped {
                    case "reverse": ops.append(.reverse)
                    case "slice": if let n = nums.last { ops.append(.drop(n)) }
                    case "splice": if let n = nums.last { ops.append(.drop(n)) }
                    case "swap": if let n = nums.first { ops.append(.swap(n)) }
                    default: break
                    }
                } else {
                    // direct array ops
                    switch meth {
                    case "reverse": ops.append(.reverse)
                    case "slice": if let n = nums.last { ops.append(.drop(n)) }
                    case "splice": if let n = nums.last { ops.append(.drop(n)) }
                    default: break
                    }
                }
            }
        }
        return ops
    }

    private static func parseHelperMap(_ js: String) -> [String: String] {
        // find object literal: NAME={ m1:function(a,b){a.reverse()}, m2:function(a,b){a.splice(0,b)} }
        var map: [String: String] = [:]
        guard let re = try? NSRegularExpression(
            pattern: #"([A-Za-z0-9_$]+)=\{([A-Za-z0-9_$]+:\s*function[^}]*\}[^{}]*)\}"#) else { return map }
        let range = NSRange(js.startIndex..., in: js)
        re.enumerateMatches(in: js, range: range) { m, _, _ in
            guard let m = m,
                  let nameR = Range(m.range(at: 1), in: js),
                  let bodyR = Range(m.range(at: 2), in: js) else { return }
            let objName = String(js[nameR])
            let body = String(js[bodyR])
            // each method: meth:function(a,b){...}
            let methRe = try? NSRegularExpression(pattern: #"([A-Za-z0-9_$]+):\s*function\(([^)]*)\)\s*\{([^}]*)\}"#)
            methRe?.enumerateMatches(in: body, range: NSRange(body.startIndex..., in: body)) { mm, _, _ in
                guard let mm = mm,
                      let mnR = Range(mm.range(at: 1), in: body),
                      let fnR = Range(mm.range(at: 3), in: body) else { return }
                let methName = String(body[mnR])
                let fnBody = String(body[fnR])
                if fnBody.contains(".reverse()") { map["\(objName).\(methName)"] = "reverse" }
                else if fnBody.contains(".splice(") { map["\(objName).\(methName)"] = "splice" }
                else if fnBody.contains(".slice(") { map["\(objName).\(methName)"] = "slice" }
                else if fnBody.contains("a[0]") { map["\(objName).\(methName)"] = "swap" }
            }
        }
        return map
    }

    private static func applyOps(_ ops: [Op], to sig: [Character]) -> [Character] {
        var a = sig
        for op in ops {
            switch op {
            case .reverse: a.reverse()
            case .drop(let n): if n >= 0 && n < a.count { a.removeFirst(n) }
            case .keep(let n): if n >= 0 && n < a.count { a = Array(a.prefix(n)) }
            case .swap(let n): if n >= 0 && n < a.count && a.count > 0 { a.swapAt(0, n) }
            }
        }
        return a
    }

    // MARK: n-param (throttle)

    /// Returns a decoded `n` value. Until the full n-transform is implemented this
    /// returns the input unchanged, which is harmless for the clients we prefer.
    static func nTransform(_ js: String, _ n: String) -> String {
        n
    }
}
