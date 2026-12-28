import AppCoreBindings
import Foundation

/// A single app-core shell. IdleKit's Bridge actor owns and serializes each instance.
public final class NativeCore {
    private let shell = AppCore()

    public init() throws {
        guard shell.protocolVersion() == 15 else {
            throw NativeError("Incompatible Idle core. Regenerate the Swift bindings.")
        }
    }

    public func send(_ event: Event) throws -> EffectBatch {
        let bytes = try shell.processEvent(event: Data(event.bincodeSerialize()))
        return try EffectBatch.bincodeDeserialize(input: Array(bytes))
    }

    public func reply(to id: UInt32, with response: Data) throws -> EffectBatch {
        let bytes = try shell.handleResponse(id: id, response: response)
        return try EffectBatch.bincodeDeserialize(input: Array(bytes))
    }

    public func read() throws -> ViewModel {
        try ViewModel.bincodeDeserialize(input: Array(shell.view()))
    }

    public static func perform(
        _ command: String, storage: URL, checkout: URL, connected: Bool, input: Data
    ) throws -> Data {
        do {
            return try executeHost(
                command: command, storage: storage.path, checkout: checkout.path,
                connected: connected, input: input)
        } catch BindingError.shell(let details) {
            throw NativeError(details)
        }
    }

    public static func validate(_ url: URL) throws -> String {
        do {
            return try validateSpec(path: url.path)
        } catch BindingError.shell(let details) {
            throw NativeError(details)
        }
    }
}

public struct NativeError: LocalizedError {
    public let errorDescription: String?
    init(_ details: String) { errorDescription = details }
}
