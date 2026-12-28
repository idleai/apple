import Foundation
import Yams

/// Make a small, reviewable change without serializing the surrounding YAML.
public struct FieldEdit: Identifiable {
    public let id = UUID()
    public let label, value, path: String
    private let source: String
    private let range: Range<String.Index>
    private let keys: [String]

    private static func node(in source: String, at keys: [String]) throws -> Node? {
        var node = try Yams.compose(yaml: source)
        for key in keys {
            if let n = Int(key), node?.sequence != nil { node = node?[n] } else { node = node?[key] }
        }
        return node
    }

    public init(label: String, path: String, source: String, keys: [String]) throws {
        let unsupported = IdleError("Open YAML to edit this field. Its formatting needs manual review.")
        guard let scalar = try Self.node(in: source, at: keys)?.scalar, let mark = scalar.mark,
            !scalar.string.isEmpty
        else { throw unsupported }
        let lines = source.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.indices.contains(mark.line - 1) else { throw unsupported }
        let line = lines[mark.line - 1]
        guard let start = line.index(line.startIndex, offsetBy: mark.column - 1, limitedBy: line.endIndex),
            start != line.endIndex
        else { throw unsupported }
        let tail = String(source[start..<line.endIndex])
        let token: String
        switch scalar.style {
        case .plain: token = scalar.string
        case .singleQuoted: token = "'" + scalar.string.replacingOccurrences(of: "'", with: "''") + "'"
        case .doubleQuoted:
            var escaped = false
            var end: String.Index?
            for i in tail.indices.dropFirst() {
                if escaped {
                    escaped = false
                } else if tail[i] == "\\" {
                    escaped = true
                } else if tail[i] == "\"" {
                    end = tail.index(after: i)
                    break
                }
            }
            guard let end else { throw unsupported }
            token = String(tail[..<end])
        default: throw unsupported
        }
        guard tail.utf8.starts(with: token.utf8) else { throw unsupported }
        self.label = label
        self.path = path
        self.source = source
        self.keys = keys
        self.value = scalar.string
        self.range = start..<source.utf8.index(start, offsetBy: token.utf8.count)
    }

    public func replacing(with text: String) throws -> String {
        if text == value { return source }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        let quoted = String(decoding: try encoder.encode(text), as: UTF8.self)
        let updated = source.replacingCharacters(in: range, with: quoted)
        guard try Self.node(in: updated, at: keys)?.scalar?.string == text else {
            throw IdleError("This change needs to be made in YAML.")
        }
        return updated
    }
}

public struct ScreenRoute: Hashable, Identifiable {
    public let id, title: String
    public let implements: [String]
    public let visits: [String]
    init(_ id: String, _ data: [String: Any]) {
        self.id = id
        title = data["title"] as? String ?? id
        implements = (data["implements"] as? [String: Any] ?? [:]).keys.sorted()
        visits = (data["visits"] as? [[String: Any]] ?? []).compactMap { $0["screen"] as? String }
    }
}

public struct ScreenInfo: Hashable, Identifiable {
    public let id, title, intent, state: String
    public let controls, links: [String]
    init(_ id: String, _ data: [String: Any]) {
        self.id = id
        title = data["title"] as? String ?? id
        intent = data["intent"] as? String ?? ""
        state = data["state"] as? String ?? ""
        links = (data["links"] as? [String] ?? []).filter { $0.hasSuffix(".png") }
        controls = (data["controls"] as? [[String: Any]] ?? []).compactMap { $0["label"] as? String }
    }
}
