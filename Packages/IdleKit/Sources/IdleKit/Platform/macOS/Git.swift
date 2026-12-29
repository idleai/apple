import Foundation

extension Checkout {
    public static func open(_ url: URL, storage: URL? = nil) throws -> Checkout {
        let store =
            try storage
            ?? FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: true
            ).appendingPathComponent("ai.idle.mac/Workspaces")
        let name = try? git(url, ["symbolic-ref", "--quiet", "--short", "HEAD"])
        let branch = name ?? (try? git(url, ["rev-parse", "--verify", "HEAD"])) ?? ""
        let result = Checkout(folder: url, branch: branch, storage: store)
        try FileManager.default.createDirectory(
            at: result.directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return result
    }

    public static func git(_ url: URL, _ args: [String]) throws -> String {
        let output = try run(URL(fileURLWithPath: "/usr/bin/git"), ["-C", url.path] + args)
        return String(decoding: output, as: UTF8.self).trimmingCharacters(in: .newlines)
    }

    public func checkBranch() throws {
        let actual =
            (try? Self.git(folder, ["symbolic-ref", "--quiet", "--short", "HEAD"]))
            ?? (try? Self.git(folder, ["rev-parse", "--verify", "HEAD"])) ?? ""
        guard actual == branch else {
            throw IdleError("This checkout changed branches. Reopen the folder before continuing.")
        }
    }
}

private func run(_ executable: URL, _ arguments: [String], input: Data = Data()) throws -> Data {
    let task = Process()
    let output = Pipe()
    let source = Pipe()
    let errors = Pipe()
    task.executableURL = executable
    task.arguments = arguments
    task.standardInput = source
    task.standardOutput = output
    task.standardError = errors
    let exited = DispatchSemaphore(value: 0)
    task.terminationHandler = { _ in exited.signal() }
    try task.run()
    let group = DispatchGroup()
    group.enter()
    let log = DataBox()
    DispatchQueue.global().async {
        log.bytes = errors.fileHandleForReading.readDataToEndOfFile()
        group.leave()
    }
    do {
        try source.fileHandleForWriting.write(contentsOf: input)
        try source.fileHandleForWriting.close()
    } catch {
        try? source.fileHandleForWriting.close()
        if task.isRunning { task.terminate() }
        throw error
    }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    exited.wait()
    group.wait()
    guard task.terminationStatus == 0 else {
        let reason = String(decoding: log.bytes.prefix(2048), as: UTF8.self).trimmingCharacters(
            in: .whitespacesAndNewlines)
        throw IdleError(
            reason.isEmpty
                ? "\(executable.lastPathComponent) exited with status \(task.terminationStatus)" : reason)
    }
    return data
}

private final class DataBox { var bytes = Data() }
