import Foundation
import Yams

private typealias Fields = [String: Any]
private func map(_ value: Any?) -> Fields { value as? Fields ?? [:] }
private func string(_ value: Any?) -> String { value as? String ?? "" }

public struct Step: Identifiable, Hashable {
    public let id, text, reference: String
    public let isAction: Bool
    public let field: String?, actor: String, condition: String
    init(_ key: String, _ value: Any?) {
        let data = map(value)
        id = key
        field = value is String ? nil : ["intent", "expect", "story", "title"].first { data[$0] is String }
        actor = string(data["as"])
        condition = string(data["when"])
        isAction = data["perform"] != nil
        reference = string(data[isAction ? "perform" : "use"])
        text =
            [value, data["intent"], data["expect"], data["story"], data["title"], reference, key]
            .compactMap { $0 as? String }.first { !$0.isEmpty } ?? key
    }
}

public struct Flow: Identifiable, Hashable {
    public let id, feature, goal, story, role: String
    public let locked: Bool
    public let steps, checks, actions: [Step]
    fileprivate init(id: String, feature: String, goal: String, data: Fields, locked: Bool) {
        self.id = id
        self.feature = feature
        self.goal = goal
        self.locked = locked || data["lock"] as? Bool == true
        story = string(data["story"])
        role = string(data["as"])
        steps = (data["steps"] as? [Fields] ?? []).compactMap { d in d.first.map { Step($0.key, $0.value) } }
        let checkMap = map(data["checks"])
        let actionMap = map(data["actions"])
        checks = checkMap.keys.sorted().map { Step($0, checkMap[$0]) }
        actions = actionMap.keys.sorted().map { Step($0, actionMap[$0]) }
    }
}

public struct SpecFile: Identifiable, Hashable {
    public var id: String { path }
    public let path, name, purpose, format, source: String
    public let flows: [Flow]
    public let issue: String?
    public var products: [String: String] = [:]
    public var modules: [String: String] = [:]
    public var screens: [Step] = []
    public var platforms: [String: String] = [:]
    public var roles: [String: String] = [:]
    public var goals: [String: String] = [:]
    public var routes: [ScreenRoute] = []
    public var screenInfo: [ScreenInfo] = []
    public var version = ""
    public var members: [String] = []
    public var protected: Bool = false

    public init(path: String, source: String, error: String? = nil) {
        self.path = path
        self.source = source
        var root = Fields()
        var failure = error
        do {
            root = map(try Yams.load(yaml: source))
            if root.isEmpty && failure == nil { failure = "Expected one YAML mapping." }
        } catch { failure = error.localizedDescription }
        issue = failure
        let product = map(root["product"])
        name =
            string(product["name"]).isEmpty
            ? URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent : string(product["name"])
        format = string(root["format"]).split(separator: "/").last.map(String.init) ?? string(root["platform"])
        purpose = string(product["purpose"] ?? root["purpose"])
        version = string(product["version"] ?? root["version"])
        roles = map(product["roles"]).compactMapValues { $0 as? String }
        platforms = map(root["platforms"]).compactMapValues { map($0)["file"] as? String }
        goals = map(root["features"]).compactMapValues { map($0)["goal"] as? String }
        routes = map(root["flows"]).sorted { $0.key < $1.key }.map { ScreenRoute($0.key, map($0.value)) }
        screenInfo = map(root["screens"]).sorted { $0.key < $1.key }.map { ScreenInfo($0.key, map($0.value)) }
        let productLocked = product["lock"] as? Bool == true
        protected = productLocked
        var indexed = [Flow]()
        for (feature, value) in map(root["features"]).sorted(by: { $0.key < $1.key }) {
            let parent = map(value)
            let locked = productLocked || parent["lock"] as? Bool == true
            if locked { protected = true }
            for (id, value) in map(parent["flows"]).sorted(by: { $0.key < $1.key }) {
                let flow = Flow(
                    id: id, feature: feature, goal: string(parent["goal"]), data: map(value), locked: locked)
                if flow.locked { protected = true }
                indexed.append(flow)
            }
        }
        flows = indexed
        products = map(root["products"]).compactMapValues { map($0)["file"] as? String }
        modules = map(root["modules"]).compactMapValues { map($0)["file"] as? String }
        members =
            Array(products.values) + Array(modules.values)
            + map(root["platforms"]).values.compactMap { map($0)["file"] as? String }
        if let model = map(root["model"])["file"] as? String { members.append(model) }
        screens = map(root["screens"]).sorted { $0.key < $1.key }.map { Step($0.key, $0.value) }
    }
}

public struct SpecChange: Identifiable, Codable, Hashable {
    public var id: String { path }
    public let path: String
    public let base: String?
    public var text: String
    public init(path: String, base: String?, text: String) {
        self.path = path
        self.base = base
        self.text = text
    }
}

public struct Goal {
    public var name = "", purpose = "", story = "", result = "", role = "member"
    public var workspace = false
    public init() {}
    public var complete: Bool {
        ![name, purpose, story, result, role].contains {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
    public func preview() throws -> [SpecChange] {
        guard complete else { throw IdleError("Enter the product, purpose, actor, story and expected result.") }
        let slug = name.lowercased().split { !$0.isASCII || !$0.isLetter && !$0.isNumber }.joined(separator: "-")
        let id = slug.first?.isLetter == true && slug != "workspace" ? slug : "product"
        func quoted(_ s: String) throws -> String { String(decoding: try JSONEncoder().encode(s), as: UTF8.self) }
        let product = try """
        format: idle-spec/0.1.2/product
        product:
          id: \(id)
          name: \(quoted(name))
          purpose: \(quoted(purpose))
          roles:
            \(quoted(role)): The person using the product.
        features:
          first-outcome:
            goal: \(quoted(purpose))
            flows:
              first-story:
                as: \(quoted(role))
                story: \(quoted(story))
                checks:
                  expected-result: \(quoted(result))

        """
        if !workspace { return [SpecChange(path: "spec/main.yaml", base: nil, text: product)] }
        let manifest = """
            format: idle-spec/0.1.2/workspace
            products:
              \(id): {file: \(id).yaml}

            """
        return [
            SpecChange(path: "spec/\(id).yaml", base: nil, text: product),
            SpecChange(path: "spec/workspace.yaml", base: nil, text: manifest),
        ]
    }
}

public struct SpecStore {
    public let checkout: Checkout
    public let compiler: URL
    public let entries: [String]
    public init(_ checkout: Checkout, compiler: URL? = nil, entries: [String] = []) {
        self.checkout = checkout
        self.entries = entries
        self.compiler = compiler ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/spec")
    }

    private func url(_ path: String) throws -> URL {
        let folder = checkout.folder
        guard !path.hasPrefix("/"), !path.split(separator: "/").contains(".."),
            path.hasSuffix(".yaml") || path.hasSuffix(".yml")
        else { throw IdleError("Invalid spec path \(path)") }
        var target = folder
        for component in path.split(separator: "/") {
            target.appendPathComponent(String(component))
            guard (try? FileManager.default.destinationOfSymbolicLink(atPath: target.path)) == nil else {
                throw IdleError("The spec path crosses a symbolic link at \(component).")
            }
        }
        guard target.standardizedFileURL.resolvingSymlinksInPath().path.hasPrefix(folder.path + "/") else {
            throw IdleError("The spec path leaves this folder.")
        }
        return target
    }

    public func scan(extra: [String] = []) throws -> [SpecFile] {
        let fm = FileManager.default
        var paths = entries + extra
        for directory in ["spec", "specs", ""] {
            let prefix = directory.isEmpty ? "" : directory + "/"
            let root = checkout.folder.appendingPathComponent(directory)
            guard fm.fileExists(atPath: root.path) else { continue }
            if !directory.isEmpty && (try? fm.destinationOfSymbolicLink(atPath: root.path)) != nil {
                throw IdleError("Choose a workspace with a local \(directory) directory.")
            }
            let names = try fm.contentsOfDirectory(atPath: root.path)
            for name in ["workspace.yaml", "main.yaml"] where names.contains(name) { paths.append(prefix + name) }
        }
        var seen = Set<String>()
        var files = [SpecFile]()
        while !paths.isEmpty {
            let path = paths.removeFirst()
            guard seen.insert(path).inserted else { continue }
            do {
                let file = try url(path)
                let info = try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
                guard info.isRegularFile == true else { throw IdleError("Expected a YAML file at \(path).") }
                guard (info.fileSize ?? 0) <= 8 * 1024 * 1024, seen.count <= 512 else {
                    throw IdleError("This spec exceeds the local scan limit.")
                }
                let doc = SpecFile(path: path, source: try String(contentsOf: file, encoding: .utf8))
                files.append(doc)
                let prefix = path.split(separator: "/").dropLast().map(String.init)
                for member in doc.members.sorted() {
                    guard !member.hasPrefix("/"), !member.split(separator: "/").contains("..") else {
                        throw IdleError("Invalid member path \(member)")
                    }
                    paths.append((prefix + [member]).joined(separator: "/"))
                }
            } catch {
                if let last = files.last, last.path == path { files.removeLast() }
                files.append(SpecFile(path: path, source: "", error: error.localizedDescription))
            }
        }
        return files
    }

    public func validate(_ changes: [SpecChange]) throws -> String {
        try checkout.checkBranch()
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(
            at: temp, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: temp) }
        let changed = Set(changes.map(\.path))
        var paths = [String]()
        for doc in try scan() where !changed.contains(doc.path) {
            if let issue = doc.issue { throw IdleError("\(doc.path) · \(issue)") }
            paths.append(doc.path)
            let file = temp.appendingPathComponent(doc.path)
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(doc.source.utf8).write(to: file)
        }
        for change in changes {
            _ = try url(change.path)
            let file = temp.appendingPathComponent(change.path)
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(change.text.utf8).write(to: file)
            paths.append(change.path)
        }
        guard !paths.isEmpty else { throw IdleError("Open a spec before checking it.") }
        let hasRoot = paths.contains {
            ["main.yaml", "workspace.yaml"].contains(($0 as NSString).lastPathComponent)
        }
        var targets = hasRoot ? [temp] : []
        for path in entries where !["workspace.yaml", "main.yaml"].contains((path as NSString).lastPathComponent) {
            targets.append(temp.appendingPathComponent(path))
        }
        if targets.isEmpty { targets.append(temp.appendingPathComponent(paths[0])) }
        func readable(_ text: String) -> String {
            text.replacingOccurrences(of: temp.resolvingSymlinksInPath().path + "/", with: "")
                .replacingOccurrences(of: temp.path + "/", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        do {
            return try targets.map { target in
                let response = try run(compiler, ["check", target.path])
                return readable(String(decoding: response, as: UTF8.self))
            }.joined(separator: "\n")
        } catch { throw IdleError(readable(error.localizedDescription)) }
    }

    /// A recording failure after the write must never invite a duplicate save.
    public func saveAndRecord(_ changes: [SpecChange]) throws -> String {
        struct Save: Encodable {
            let id = UUID().uuidString
            let path: String
            let base: String?
            let text: String
        }
        try save(changes)
        do {
            for change in changes {
                let event = Save(path: change.path, base: change.base, text: change.text)
                _ = try run(
                    checkout.host, ["save", checkout.directory.path, checkout.folder.path],
                    input: JSONEncoder().encode(event))
            }
            return "Saved, validated and recorded in Activity."
        } catch {
            return "Saved and validated. Recording in Activity was interrupted. \(error.localizedDescription)"
        }
    }

    public func save(_ changes: [SpecChange]) throws {
        guard !changes.isEmpty, Set(changes.map(\.path)).count == changes.count else {
            throw IdleError("Review each file once.")
        }
        _ = try validate(changes)
        try checkout.checkBranch()
        let fm = FileManager.default
        let destinations = try changes.map { change -> URL in
            let file = try url(change.path)
            if let base = change.base {
                guard try Data(contentsOf: file) == Data(base.utf8) else {
                    throw IdleError("\(change.path) changed on disk. Reopen it before saving.")
                }
            } else if fm.fileExists(atPath: file.path) {
                throw IdleError("\(change.path) already exists.")
            }
            return file
        }
        guard changes.count == 1 || changes.allSatisfy({ $0.base == nil }) else {
            throw IdleError("Review edits to existing files separately.")
        }
        var created: [(URL, Data)] = []
        do {
            for (change, file) in zip(changes, destinations) {
                try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                let bytes = Data(change.text.utf8)
                if change.base == nil {
                    try bytes.write(to: file, options: .withoutOverwriting)
                    created.append((file, bytes))
                } else {
                    guard try Data(contentsOf: file) == Data(change.base!.utf8) else {
                        throw IdleError("The file changed during review.")
                    }
                    try bytes.write(to: file, options: .atomic)
                }
            }
        } catch {
            for (url, data) in created where (try? Data(contentsOf: url)) == data { try? fm.removeItem(at: url) }
            throw error
        }
    }
}
