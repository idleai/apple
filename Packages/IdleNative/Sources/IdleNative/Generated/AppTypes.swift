import Serde

func serializeArray<T, S: Serializer>(
    value: [T],
    serializer: S,
    serializeElement: (T, S) throws -> Void
) throws {
    try serializer.serialize_len(value: value.count)
    for item in value {
        try serializeElement(item, serializer)
    }
}

func deserializeArray<T, D: Deserializer>(
    deserializer: D,
    deserializeElement: (D) throws -> T
) throws -> [T] {
    let length = try deserializer.deserialize_len()
    var obj: [T] = []
    for _ in 0..<length {
        obj.append(try deserializeElement(deserializer))
    }
    return obj
}

func serializeOption<T, S: Serializer>(
    value: T?,
    serializer: S,
    serializeElement: (T, S) throws -> Void
) throws {
    if let value = value {
        try serializer.serialize_option_tag(value: true)
        try serializeElement(value, serializer)
    } else {
        try serializer.serialize_option_tag(value: false)
    }
}

func deserializeOption<T, D: Deserializer>(
    deserializer: D,
    deserializeElement: (D) throws -> T
) throws -> T? {
    let tag = try deserializer.deserialize_option_tag()
    if tag {
        return try deserializeElement(deserializer)
    } else {
        return nil
    }
}

/// Recorded category, including records without a supported activity adapter.
indirect public enum ActivityKind: Hashable, Equatable {
    /// Conversation or editing session.
    case session
    /// Agent execution.
    case turn
    /// Message, reasoning, plan or summary.
    case message
    /// Tool or terminal call.
    case tool
    /// File interaction or revision.
    case file
    /// Git commit.
    case commit
    /// Annotation or diagnostic.
    case note
    /// Recorded identity.
    case author
    /// Explicit logical connection.
    case link
    /// Exact captured input.
    case original
    /// Chain initialization, without an invented activity.
    case initialization
    /// Unsupported record whose original bytes remain available.
    case unknown

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .session:
            try serializer.serialize_variant_index(value: 0)
        case .turn:
            try serializer.serialize_variant_index(value: 1)
        case .message:
            try serializer.serialize_variant_index(value: 2)
        case .tool:
            try serializer.serialize_variant_index(value: 3)
        case .file:
            try serializer.serialize_variant_index(value: 4)
        case .commit:
            try serializer.serialize_variant_index(value: 5)
        case .note:
            try serializer.serialize_variant_index(value: 6)
        case .author:
            try serializer.serialize_variant_index(value: 7)
        case .link:
            try serializer.serialize_variant_index(value: 8)
        case .original:
            try serializer.serialize_variant_index(value: 9)
        case .initialization:
            try serializer.serialize_variant_index(value: 10)
        case .unknown:
            try serializer.serialize_variant_index(value: 11)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ActivityKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .session
        case 1:
            try deserializer.decrease_container_depth()
            return .turn
        case 2:
            try deserializer.decrease_container_depth()
            return .message
        case 3:
            try deserializer.decrease_container_depth()
            return .tool
        case 4:
            try deserializer.decrease_container_depth()
            return .file
        case 5:
            try deserializer.decrease_container_depth()
            return .commit
        case 6:
            try deserializer.decrease_container_depth()
            return .note
        case 7:
            try deserializer.decrease_container_depth()
            return .author
        case 8:
            try deserializer.decrease_container_depth()
            return .link
        case 9:
            try deserializer.decrease_container_depth()
            return .original
        case 10:
            try deserializer.decrease_container_depth()
            return .initialization
        case 11:
            try deserializer.decrease_container_depth()
            return .unknown
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ActivityKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ActivityKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Replayed bytes are never labelled complete when a predecessor is missing.
indirect public enum BlockState: Hashable, Equatable {
    /// Known bytes, with prefix completeness and lifecycle separately reported.
    case content(bytes: [UInt8], complete: Bool, finished: Bool, head: String)
    /// Required payload bytes have not been resolved.
    case unavailable(String)
    /// Divergent branches, quarantined records or invalid predecessor links.
    case conflicted(String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .content(let bytes, let complete, let finished, let head):
            try serializer.serialize_variant_index(value: 0)
            try serializeArray(value: bytes, serializer: serializer) { item, serializer in
                try serializer.serialize_u8(value: item)
            }
            try serializer.serialize_bool(value: complete)
            try serializer.serialize_bool(value: finished)
            try serializer.serialize_str(value: head)
        case .unavailable(let x):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: x)
        case .conflicted(let x):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: x)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> BlockState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let bytes = try deserializeArray(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u8()
            }
            let complete = try deserializer.deserialize_bool()
            let finished = try deserializer.deserialize_bool()
            let head = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .content(bytes: bytes, complete: complete, finished: finished, head: head)
        case 1:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .unavailable(x)
        case 2:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .conflicted(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for BlockState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> BlockState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Replayed content state from the engine's immutable Append/Replace model.
public struct BlockView: Hashable, Equatable {
    /// Full logical block identity.
    public var block: String
    /// Recorded block position, if supplied.
    public var position: UInt32?
    /// Tool attempt identity; absent for message blocks.
    public var attempt: String?
    /// Recorded output channel, absent for message blocks.
    public var channel: String?
    /// Recorded UTF-8 MIME type when available; absence does not imply text.
    public var mediaType: String?
    /// Reconstructed content or explicit uncertainty.
    public var state: BlockState

    public init(block: String, position: UInt32?, attempt: String?, channel: String?, mediaType: String?, state: BlockState) {
        self.block = block
        self.position = position
        self.attempt = attempt
        self.channel = channel
        self.mediaType = mediaType
        self.state = state
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.block)
        try serializeOption(value: self.position, serializer: serializer) { value, serializer in
            try serializer.serialize_u32(value: value)
        }
        try serializeOption(value: self.attempt, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.channel, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.mediaType, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.state.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> BlockView {
        try deserializer.increase_container_depth()
        let block = try deserializer.deserialize_str()
        let position = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let attempt = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let channel = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let mediaType = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let state = try BlockState.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return BlockView(block: block, position: position, attempt: attempt, channel: channel, mediaType: mediaType, state: state)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> BlockView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Actions routed to the bootstrap reducer.
indirect public enum BootstrapEvent: Hashable, Equatable {
    /// Load the host's client information, or retry a failed load.
    case load

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .load:
            try serializer.serialize_variant_index(value: 0)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> BootstrapEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .load
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for BootstrapEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> BootstrapEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Observation cache accounting, with selected and expanded items pinned.
public struct CacheStatus: Hashable, Equatable {
    /// Number of currently retained full observations.
    public var observations: UInt32
    /// Observations evicted since the last context reset or refresh.
    public var evicted: UInt64

    public init(observations: UInt32, evicted: UInt64) {
        self.observations = observations
        self.evicted = evicted
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.observations)
        try serializer.serialize_u64(value: self.evicted)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> CacheStatus {
        try deserializer.increase_container_depth()
        let observations = try deserializer.deserialize_u32()
        let evicted = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return CacheStatus(observations: observations, evicted: evicted)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> CacheStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Lossless file comparison; byte ranges are not rendered line hunks.
indirect public enum Comparison: Hashable, Equatable {
    /// At least one complete side is unavailable.
    case unavailable
    /// Both exact snapshots are equal.
    case identical
    /// Replace the before range with the indicated after bytes.
    case changed(beforeStart: UInt64, beforeEnd: UInt64, afterStart: UInt64, afterEnd: UInt64)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unavailable:
            try serializer.serialize_variant_index(value: 0)
        case .identical:
            try serializer.serialize_variant_index(value: 1)
        case .changed(let beforeStart, let beforeEnd, let afterStart, let afterEnd):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_u64(value: beforeStart)
            try serializer.serialize_u64(value: beforeEnd)
            try serializer.serialize_u64(value: afterStart)
            try serializer.serialize_u64(value: afterEnd)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Comparison {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 1:
            try deserializer.decrease_container_depth()
            return .identical
        case 2:
            let beforeStart = try deserializer.deserialize_u64()
            let beforeEnd = try deserializer.deserialize_u64()
            let afterStart = try deserializer.deserialize_u64()
            let afterEnd = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .changed(beforeStart: beforeStart, beforeEnd: beforeEnd, afterStart: afterStart, afterEnd: afterEnd)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for Comparison: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Comparison {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Advertised compute features, still subject to grants and runtime policy.
indirect public enum ComputeFeature: Hashable, Equatable {
    /// Agent session execution.
    case sessions
    /// Remote file operations.
    case files
    /// Remote process operations.
    case processes
    /// Model installation and serving.
    case localModels

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .sessions:
            try serializer.serialize_variant_index(value: 0)
        case .files:
            try serializer.serialize_variant_index(value: 1)
        case .processes:
            try serializer.serialize_variant_index(value: 2)
        case .localModels:
            try serializer.serialize_variant_index(value: 3)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ComputeFeature {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .sessions
        case 1:
            try deserializer.decrease_container_depth()
            return .files
        case 2:
            try deserializer.decrease_container_depth()
            return .processes
        case 3:
            try deserializer.decrease_container_depth()
            return .localModels
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ComputeFeature: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ComputeFeature {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host publication in the enclosing workspace, not global ownership state.
public struct ComputeHostInfo: Hashable, Equatable {
    /// Reusable compute identity.
    public var id: String
    /// Actual owner, distinct from this client's contributor.
    public var owner: String
    /// Display label.
    public var name: String
    /// Workspace publication revision.
    public var revision: UInt64
    /// Runtime-advertised features.
    public var features: [ComputeFeature]
    /// Last reported health.
    public var health: ResourceHealth

    public init(id: String, owner: String, name: String, revision: UInt64, features: [ComputeFeature], health: ResourceHealth) {
        self.id = id
        self.owner = owner
        self.name = name
        self.revision = revision
        self.features = features
        self.health = health
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.owner)
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_u64(value: self.revision)
        try serializeArray(value: self.features, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.health.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ComputeHostInfo {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let owner = try deserializer.deserialize_str()
        let name = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let features = try deserializeArray(deserializer: deserializer) { deserializer in
            try ComputeFeature.deserialize(deserializer: deserializer)
        }
        let health = try ResourceHealth.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ComputeHostInfo(id: id, owner: owner, name: name, revision: revision, features: features, health: health)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ComputeHostInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host row with currently permitted and supported actions.
public struct ComputeHostView: Hashable, Equatable {
    /// Publication details, including its actual owner.
    public var host: ComputeHostInfo
    /// Health after freshness and connection checks.
    public var availability: ResourceAvailability
    /// Supported actions after independent compute grants and pending work.
    public var actions: [ResourcePermission]

    public init(host: ComputeHostInfo, availability: ResourceAvailability, actions: [ResourcePermission]) {
        self.host = host
        self.availability = availability
        self.actions = actions
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.host.serialize(serializer: serializer)
        try self.availability.serialize(serializer: serializer)
        try serializeArray(value: self.actions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ComputeHostView {
        try deserializer.increase_container_depth()
        let host = try ComputeHostInfo.deserialize(deserializer: deserializer)
        let availability = try ResourceAvailability.deserialize(deserializer: deserializer)
        let actions = try deserializeArray(deserializer: deserializer) { deserializer in
            try ResourcePermission.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ComputeHostView(host: host, availability: availability, actions: actions)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ComputeHostView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Operations dispatched to the selected standalone or managed adapter.
indirect public enum ConfigurationAction: Hashable, Equatable {
    /// Read the latest authorized document and editing capability.
    case load
    /// Atomically authorize, check revision, persist and retain the result.
    case save(ConfigurationSave)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .load:
            try serializer.serialize_variant_index(value: 0)
        case .save(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .load
        case 1:
            let x = try ConfigurationSave.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .save(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exact coordination route and authenticated workspace audience.
public struct ConfigurationContext: Hashable, Equatable {
    /// Host-configured adapter name, without credentials.
    public var provider: String
    /// Workspace owning the configuration.
    public var workspaceId: String
    /// Authenticated contributor, independent of provider credentials.
    public var contributorId: String
    /// Workspace's logical chain binding.
    public var chain: String
    /// Standalone or managed coordination.
    public var mode: WorkspaceMode

    public init(provider: String, workspaceId: String, contributorId: String, chain: String, mode: WorkspaceMode) {
        self.provider = provider
        self.workspaceId = workspaceId
        self.contributorId = contributorId
        self.chain = chain
        self.mode = mode
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.provider)
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.chain)
        try self.mode.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationContext {
        try deserializer.increase_container_depth()
        let provider = try deserializer.deserialize_str()
        let workspaceId = try deserializer.deserialize_str()
        let contributorId = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        let mode = try WorkspaceMode.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ConfigurationContext(provider: provider, workspaceId: workspaceId, contributorId: contributorId, chain: chain, mode: mode)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationContext {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Separate navigation and revision scopes.
indirect public enum ConfigurationDocument: Hashable, Equatable {
    /// General workspace settings.
    case settings
    /// Agent rules interpreted and enforced by Evo.
    case agentRules

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .settings:
            try serializer.serialize_variant_index(value: 0)
        case .agentRules:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationDocument {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .settings
        case 1:
            try deserializer.decrease_container_depth()
            return .agentRules
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationDocument: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationDocument {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host-retained editor state. Restoring this never grants editing permission,
/// claims a committed revision or submits an unresolved write automatically.
public struct ConfigurationDraft: Hashable, Equatable {
    /// Exact provider, workspace, contributor, chain and mode of the original editor.
    public var context: ConfigurationContext
    /// Independent document scope.
    public var document: ConfigurationDocument
    /// Original saved value against which the draft was edited.
    public var base: ConfigurationRecord?
    /// Current text, including invalid intermediate JSON.
    public var value: ConfigurationValue
    /// Original immutable save when delivery or acknowledgement is uncertain.
    public var pending: ConfigurationSave?

    public init(context: ConfigurationContext, document: ConfigurationDocument, base: ConfigurationRecord?, value: ConfigurationValue, pending: ConfigurationSave?) {
        self.context = context
        self.document = document
        self.base = base
        self.value = value
        self.pending = pending
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.document.serialize(serializer: serializer)
        try serializeOption(value: self.base, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.value.serialize(serializer: serializer)
        try serializeOption(value: self.pending, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationDraft {
        try deserializer.increase_container_depth()
        let context = try ConfigurationContext.deserialize(deserializer: deserializer)
        let document = try ConfigurationDocument.deserialize(deserializer: deserializer)
        let base = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationRecord.deserialize(deserializer: deserializer)
        }
        let value = try ConfigurationValue.deserialize(deserializer: deserializer)
        let pending = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationSave.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ConfigurationDraft(context: context, document: document, base: base, value: value, pending: pending)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationDraft {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client intents currently available for a document editor.
indirect public enum ConfigurationEditorAction: Hashable, Equatable {
    /// Edit the current draft, including while saving or temporarily disconnected.
    case edit
    /// Submit the valid changed draft with a new request identity.
    case save
    /// Recover an uncertain save using its unchanged identity and payload.
    case retrySave
    /// Replace the draft with the latest confirmed document.
    case discard
    /// Retain a reviewed draft against the latest confirmed revision.
    case rebase

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .edit:
            try serializer.serialize_variant_index(value: 0)
        case .save:
            try serializer.serialize_variant_index(value: 1)
        case .retrySave:
            try serializer.serialize_variant_index(value: 2)
        case .discard:
            try serializer.serialize_variant_index(value: 3)
        case .rebase:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationEditorAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .edit
        case 1:
            try deserializer.decrease_container_depth()
            return .save
        case 2:
            try deserializer.decrease_container_depth()
            return .retrySave
        case 3:
            try deserializer.decrease_container_depth()
            return .discard
        case 4:
            try deserializer.decrease_container_depth()
            return .rebase
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationEditorAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationEditorAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One document's current value, draft and independent asynchronous feedback.
public struct ConfigurationEditorView: Hashable, Equatable {
    /// Latest provider-confirmed value; None may mean absent or not loaded yet.
    public var current: ConfigurationRecord?
    /// Saved revision from which this draft was edited; None means create-if-absent.
    public var baseRevision: UInt64?
    /// Full editable content, including invalid intermediate text.
    public var draft: ConfigurationValue
    /// Whether the draft differs from its original saved value.
    public var dirty: Bool
    /// Newer provider content differs from the draft's base; explicit review needed.
    public var conflict: Bool
    /// Syntactic document validation only, never a policy decision.
    public var validationError: ConfigurationError?
    /// Read state, separate from save state.
    public var load: ConfigurationLoadState
    /// Current or most recent save outcome.
    public var save: ConfigurationSaveState
    /// Original in-flight or uncertain payload; newer edits cannot mutate it.
    public var pending: ConfigurationSave?
    /// Available client actions; providers still authorize every effect.
    public var actions: [ConfigurationEditorAction]

    public init(current: ConfigurationRecord?, baseRevision: UInt64?, draft: ConfigurationValue, dirty: Bool, conflict: Bool, validationError: ConfigurationError?, load: ConfigurationLoadState, save: ConfigurationSaveState, pending: ConfigurationSave?, actions: [ConfigurationEditorAction]) {
        self.current = current
        self.baseRevision = baseRevision
        self.draft = draft
        self.dirty = dirty
        self.conflict = conflict
        self.validationError = validationError
        self.load = load
        self.save = save
        self.pending = pending
        self.actions = actions
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.current, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.baseRevision, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try self.draft.serialize(serializer: serializer)
        try serializer.serialize_bool(value: self.dirty)
        try serializer.serialize_bool(value: self.conflict)
        try serializeOption(value: self.validationError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.load.serialize(serializer: serializer)
        try self.save.serialize(serializer: serializer)
        try serializeOption(value: self.pending, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.actions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationEditorView {
        try deserializer.increase_container_depth()
        let current = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationRecord.deserialize(deserializer: deserializer)
        }
        let baseRevision = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let draft = try ConfigurationValue.deserialize(deserializer: deserializer)
        let dirty = try deserializer.deserialize_bool()
        let conflict = try deserializer.deserialize_bool()
        let validationError = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationError.deserialize(deserializer: deserializer)
        }
        let load = try ConfigurationLoadState.deserialize(deserializer: deserializer)
        let save = try ConfigurationSaveState.deserialize(deserializer: deserializer)
        let pending = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationSave.deserialize(deserializer: deserializer)
        }
        let actions = try deserializeArray(deserializer: deserializer) { deserializer in
            try ConfigurationEditorAction.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ConfigurationEditorView(current: current, baseRevision: baseRevision, draft: draft, dirty: dirty, conflict: conflict, validationError: validationError, load: load, save: save, pending: pending, actions: actions)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationEditorView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Safe feedback without credentials or private diagnostics.
public struct ConfigurationError: Hashable, Equatable {
    /// Machine-readable class.
    public var kind: ConfigurationErrorKind
    /// User-presentable explanation.
    public var message: String

    public init(kind: ConfigurationErrorKind, message: String) {
        self.kind = kind
        self.message = message
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.message)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationError {
        try deserializer.increase_container_depth()
        let kind = try ConfigurationErrorKind.deserialize(deserializer: deserializer)
        let message = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return ConfigurationError(kind: kind, message: message)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationError {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Presentable error classes; no sandbox or execution decision happens here.
indirect public enum ConfigurationErrorKind: Hashable, Equatable {
    /// Invalid client intent or intermediate JSON text.
    case invalidInput
    /// Mismatched, malformed or regressing provider response.
    case invalidData
    /// Provider requires authentication.
    case unauthenticated
    /// Provider rejected current authorization.
    case forbidden
    /// Revision or current configuration conflicts with the write.
    case conflict
    /// Provider or transport cannot currently respond.
    case unavailable
    /// Unsupported document format or operation.
    case unsupported

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .invalidInput:
            try serializer.serialize_variant_index(value: 0)
        case .invalidData:
            try serializer.serialize_variant_index(value: 1)
        case .unauthenticated:
            try serializer.serialize_variant_index(value: 2)
        case .forbidden:
            try serializer.serialize_variant_index(value: 3)
        case .conflict:
            try serializer.serialize_variant_index(value: 4)
        case .unavailable:
            try serializer.serialize_variant_index(value: 5)
        case .unsupported:
            try serializer.serialize_variant_index(value: 6)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationErrorKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .invalidInput
        case 1:
            try deserializer.decrease_container_depth()
            return .invalidData
        case 2:
            try deserializer.decrease_container_depth()
            return .unauthenticated
        case 3:
            try deserializer.decrease_container_depth()
            return .forbidden
        case 4:
            try deserializer.decrease_container_depth()
            return .conflict
        case 5:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 6:
            try deserializer.decrease_container_depth()
            return .unsupported
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationErrorKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationErrorKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client intents, with internal completions excluded from the shell input codec.
indirect public enum ConfigurationEvent: Hashable, Equatable {
    /// Select an authenticated context and load both documents.
    case connect(ConfigurationContext)
    /// Reload both documents while preserving drafts and unresolved saves.
    case refresh
    /// Replace a document's draft text, including invalid intermediate JSON.
    case edit(document: ConfigurationDocument, json: String)
    /// Discard a draft in favor of the latest confirmed value, unless saving.
    case discard(ConfigurationDocument)
    /// Retain the draft against the exact revision reviewed in a conflict.
    case rebase(document: ConfigurationDocument, reviewedRevision: UInt64?)
    /// Submit a changed, valid draft with a new host-persisted identity.
    case save(document: ConfigurationDocument, request: ConfigurationRequest)
    /// Recover an uncertain save by resending its exact original request.
    case retrySave(ConfigurationDocument)
    /// Stop effects after loss of delivery continuity, retaining both drafts.
    case suspend
    /// Reload the same context before offering save or retry actions.
    case reconnect
    /// Retire all continuations and clear this context's data.
    case disconnect
    /// Restore a host-retained draft after loading its current authorized document.
    /// Preserve newer edits while recovering any original unresolved save.
    case restore(ConfigurationDraft)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .refresh:
            try serializer.serialize_variant_index(value: 1)
        case .edit(let document, let json):
            try serializer.serialize_variant_index(value: 2)
            try document.serialize(serializer: serializer)
            try serializer.serialize_str(value: json)
        case .discard(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        case .rebase(let document, let reviewedRevision):
            try serializer.serialize_variant_index(value: 4)
            try document.serialize(serializer: serializer)
            try serializeOption(value: reviewedRevision, serializer: serializer) { value, serializer in
                try serializer.serialize_u64(value: value)
            }
        case .save(let document, let request):
            try serializer.serialize_variant_index(value: 5)
            try document.serialize(serializer: serializer)
            try request.serialize(serializer: serializer)
        case .retrySave(let x):
            try serializer.serialize_variant_index(value: 6)
            try x.serialize(serializer: serializer)
        case .suspend:
            try serializer.serialize_variant_index(value: 7)
        case .reconnect:
            try serializer.serialize_variant_index(value: 8)
        case .disconnect:
            try serializer.serialize_variant_index(value: 9)
        case .restore(let x):
            try serializer.serialize_variant_index(value: 10)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ConfigurationContext.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .refresh
        case 2:
            let document = try ConfigurationDocument.deserialize(deserializer: deserializer)
            let json = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .edit(document: document, json: json)
        case 3:
            let x = try ConfigurationDocument.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .discard(x)
        case 4:
            let document = try ConfigurationDocument.deserialize(deserializer: deserializer)
            let reviewedRevision = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u64()
            }
            try deserializer.decrease_container_depth()
            return .rebase(document: document, reviewedRevision: reviewedRevision)
        case 5:
            let document = try ConfigurationDocument.deserialize(deserializer: deserializer)
            let request = try ConfigurationRequest.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .save(document: document, request: request)
        case 6:
            let x = try ConfigurationDocument.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .retrySave(x)
        case 7:
            try deserializer.decrease_container_depth()
            return .suspend
        case 8:
            try deserializer.decrease_container_depth()
            return .reconnect
        case 9:
            try deserializer.decrease_container_depth()
            return .disconnect
        case 10:
            let x = try ConfigurationDraft.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .restore(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Loading state independent of pending edits and save feedback.
indirect public enum ConfigurationLoadState: Hashable, Equatable {
    /// No selected context.
    case idle
    /// An initial or recovery read is in flight; saving waits for its result.
    case loading
    /// Current read completed, including an explicitly absent document.
    case ready
    /// Delivery continuity was lost; reload before saving.
    case suspended
    /// Read failed; any previous draft is retained.
    case failed(ConfigurationError)
    /// A background read is in flight; the confirmed value remains usable.
    case refreshing

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .suspended:
            try serializer.serialize_variant_index(value: 3)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .refreshing:
            try serializer.serialize_variant_index(value: 5)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationLoadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            try deserializer.decrease_container_depth()
            return .suspended
        case 4:
            let x = try ConfigurationError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        case 5:
            try deserializer.decrease_container_depth()
            return .refreshing
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationLoadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationLoadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A fully scoped configuration effect; persistence belongs to the provider.
public struct ConfigurationOperation: Hashable, Equatable {
    /// Authenticated provider and workspace binding.
    public var context: ConfigurationContext
    /// Independently versioned document.
    public var document: ConfigurationDocument
    /// Read or conditional write.
    public var action: ConfigurationAction

    public init(context: ConfigurationContext, document: ConfigurationDocument, action: ConfigurationAction) {
        self.context = context
        self.document = document
        self.action = action
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.document.serialize(serializer: serializer)
        try self.action.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationOperation {
        try deserializer.increase_container_depth()
        let context = try ConfigurationContext.deserialize(deserializer: deserializer)
        let document = try ConfigurationDocument.deserialize(deserializer: deserializer)
        let action = try ConfigurationAction.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ConfigurationOperation(context: context, document: document, action: action)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationOperation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider-confirmed value; drafts never manufacture a revision.
public struct ConfigurationRecord: Hashable, Equatable {
    /// Positive, increasing revision within this workspace/document scope.
    public var revision: UInt64
    /// Complete persisted value.
    public var value: ConfigurationValue

    public init(revision: UInt64, value: ConfigurationValue) {
        self.revision = revision
        self.value = value
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u64(value: self.revision)
        try self.value.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationRecord {
        try deserializer.increase_container_depth()
        let revision = try deserializer.deserialize_u64()
        let value = try ConfigurationValue.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ConfigurationRecord(revision: revision, value: value)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationRecord {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host-persisted retry identity, never a Crux continuation ID.
public struct ConfigurationRequest: Hashable, Equatable {
    /// Unique across mutations for this contributor/workspace.
    public var requestId: String
    /// Original first-receipt deadline in provider-clock Unix milliseconds.
    public var expiresAtMs: UInt64

    public init(requestId: String, expiresAtMs: UInt64) {
        self.requestId = requestId
        self.expiresAtMs = expiresAtMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.requestId)
        try serializer.serialize_u64(value: self.expiresAtMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationRequest {
        try deserializer.increase_container_depth()
        let requestId = try deserializer.deserialize_str()
        let expiresAtMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return ConfigurationRequest(requestId: requestId, expiresAtMs: expiresAtMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationRequest {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Generated-shell result matching the Rust result's binary layout.
indirect public enum ConfigurationResponse: Hashable, Equatable {
    /// Provider-confirmed result.
    case ok(ConfigurationResult)
    /// Read error or uncertain save transport.
    case err(ConfigurationError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ConfigurationResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try ConfigurationError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider-confirmed outcomes, distinct from transport-level failures.
indirect public enum ConfigurationResult: Hashable, Equatable {
    /// Authorized read, including a document that has never existed.
    case loaded(ConfigurationSnapshot)
    /// Persisted value and its authority-assigned revision, after durable commit.
    case saved(request: ConfigurationRequest, snapshot: ConfigurationSnapshot)
    /// Definite, retained refusal: this exact request did not commit.
    case rejected(request: ConfigurationRequest, error: ConfigurationError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .loaded(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .saved(let request, let snapshot):
            try serializer.serialize_variant_index(value: 1)
            try request.serialize(serializer: serializer)
            try snapshot.serialize(serializer: serializer)
        case .rejected(let request, let error):
            try serializer.serialize_variant_index(value: 2)
            try request.serialize(serializer: serializer)
            try error.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ConfigurationSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .loaded(x)
        case 1:
            let request = try ConfigurationRequest.deserialize(deserializer: deserializer)
            let snapshot = try ConfigurationSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .saved(request: request, snapshot: snapshot)
        case 2:
            let request = try ConfigurationRequest.deserialize(deserializer: deserializer)
            let error = try ConfigurationError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .rejected(request: request, error: error)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Immutable conditional write retained until a definite outcome is known.
public struct ConfigurationSave: Hashable, Equatable {
    /// Retry identity and original deadline supplied by the host.
    public var request: ConfigurationRequest
    /// Required current revision, or create only if never present.
    public var expectedRevision: UInt64?
    /// Exact submitted value; editing while saving does not change it.
    public var value: ConfigurationValue

    public init(request: ConfigurationRequest, expectedRevision: UInt64?, value: ConfigurationValue) {
        self.request = request
        self.expectedRevision = expectedRevision
        self.value = value
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.request.serialize(serializer: serializer)
        try serializeOption(value: self.expectedRevision, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try self.value.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationSave {
        try deserializer.increase_container_depth()
        let request = try ConfigurationRequest.deserialize(deserializer: deserializer)
        let expectedRevision = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let value = try ConfigurationValue.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ConfigurationSave(request: request, expectedRevision: expectedRevision, value: value)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationSave {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Save feedback never treats dispatch or receipt as a successful commit.
indirect public enum ConfigurationSaveState: Hashable, Equatable {
    /// No save feedback yet, or a draft was discarded.
    case idle
    /// Original immutable save is in flight.
    case saving
    /// Provider confirmed the committed revision; newer edits may still be pending.
    case saved(UInt64)
    /// Provider confirmed rejection, or the client intent was invalid.
    case failed(ConfigurationError)
    /// Outcome is unknown; only the unchanged original request may be retried.
    case uncertain(ConfigurationError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .saving:
            try serializer.serialize_variant_index(value: 1)
        case .saved(let x):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_u64(value: x)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        case .uncertain(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationSaveState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .saving
        case 2:
            let x = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .saved(x)
        case 3:
            let x = try ConfigurationError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        case 4:
            let x = try ConfigurationError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .uncertain(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConfigurationSaveState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationSaveState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authorized read or committed replacement from either provider.
public struct ConfigurationSnapshot: Hashable, Equatable {
    /// Exact route, scope and audience of the operation.
    public var context: ConfigurationContext
    /// Requested settings or rules scope.
    public var document: ConfigurationDocument
    /// None only if this document has never existed in this scope.
    public var record: ConfigurationRecord?
    /// Provider-supplied ability to attempt a write; every write is reauthorized.
    public var canEdit: Bool

    public init(context: ConfigurationContext, document: ConfigurationDocument, record: ConfigurationRecord?, canEdit: Bool) {
        self.context = context
        self.document = document
        self.record = record
        self.canEdit = canEdit
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.document.serialize(serializer: serializer)
        try serializeOption(value: self.record, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_bool(value: self.canEdit)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationSnapshot {
        try deserializer.increase_container_depth()
        let context = try ConfigurationContext.deserialize(deserializer: deserializer)
        let document = try ConfigurationDocument.deserialize(deserializer: deserializer)
        let record = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationRecord.deserialize(deserializer: deserializer)
        }
        let canEdit = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return ConfigurationSnapshot(context: context, document: document, record: record, canEdit: canEdit)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Opaque domain configuration; the editor does not interpret policy fields.
public struct ConfigurationValue: Hashable, Equatable {
    /// Document format version, independent of the provider's revision.
    public var schemaVersion: UInt32
    /// Complete JSON object text, retaining fields unknown to this client.
    public var json: String

    public init(schemaVersion: UInt32, json: String) {
        self.schemaVersion = schemaVersion
        self.json = json
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.schemaVersion)
        try serializer.serialize_str(value: self.json)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationValue {
        try deserializer.increase_container_depth()
        let schemaVersion = try deserializer.deserialize_u32()
        let json = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return ConfigurationValue(schemaVersion: schemaVersion, json: json)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationValue {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared settings and rules state consumed by every client surface.
public struct ConfigurationViewModel: Hashable, Equatable {
    /// Active provider/workspace/audience binding.
    public var context: ConfigurationContext?
    /// General settings editor.
    public var settings: ConfigurationEditorView
    /// Agent rules editor with its own revision and draft.
    public var agentRules: ConfigurationEditorView
    /// Invalid context or client action, independent of provider feedback.
    public var actionError: ConfigurationError?
    /// Dirty editors and unresolved saves for host persistence, scoped independently.
    public var drafts: [ConfigurationDraft]

    public init(context: ConfigurationContext?, settings: ConfigurationEditorView, agentRules: ConfigurationEditorView, actionError: ConfigurationError?, drafts: [ConfigurationDraft]) {
        self.context = context
        self.settings = settings
        self.agentRules = agentRules
        self.actionError = actionError
        self.drafts = drafts
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.context, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.settings.serialize(serializer: serializer)
        try self.agentRules.serialize(serializer: serializer)
        try serializeOption(value: self.actionError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.drafts, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConfigurationViewModel {
        try deserializer.increase_container_depth()
        let context = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationContext.deserialize(deserializer: deserializer)
        }
        let settings = try ConfigurationEditorView.deserialize(deserializer: deserializer)
        let agentRules = try ConfigurationEditorView.deserialize(deserializer: deserializer)
        let actionError = try deserializeOption(deserializer: deserializer) { deserializer in
            try ConfigurationError.deserialize(deserializer: deserializer)
        }
        let drafts = try deserializeArray(deserializer: deserializer) { deserializer in
            try ConfigurationDraft.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ConfigurationViewModel(context: context, settings: settings, agentRules: agentRules, actionError: actionError, drafts: drafts)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConfigurationViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A connection is ready only after its replacement read or inventory check.
indirect public enum ConnectionStatus: Hashable, Equatable {
    /// No active join or retry.
    case stopped
    /// Opening an authorized transport.
    case connecting
    /// Transport is open; the remote identity has not been accepted yet.
    case authenticating
    /// Replacing cached state or checking the shared inventory.
    case reconciling
    /// Records have arrived but referenced content is still missing.
    case missingContent
    /// Current at the last completed reconciliation.
    case live
    /// Waiting for the host's retry timer.
    case waiting
    /// A fresh invitation or authorization is required.
    case expired
    /// Recovery failed and requires an explicit retry.
    case failed

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .stopped:
            try serializer.serialize_variant_index(value: 0)
        case .connecting:
            try serializer.serialize_variant_index(value: 1)
        case .authenticating:
            try serializer.serialize_variant_index(value: 2)
        case .reconciling:
            try serializer.serialize_variant_index(value: 3)
        case .missingContent:
            try serializer.serialize_variant_index(value: 4)
        case .live:
            try serializer.serialize_variant_index(value: 5)
        case .waiting:
            try serializer.serialize_variant_index(value: 6)
        case .expired:
            try serializer.serialize_variant_index(value: 7)
        case .failed:
            try serializer.serialize_variant_index(value: 8)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ConnectionStatus {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .stopped
        case 1:
            try deserializer.decrease_container_depth()
            return .connecting
        case 2:
            try deserializer.decrease_container_depth()
            return .authenticating
        case 3:
            try deserializer.decrease_container_depth()
            return .reconciling
        case 4:
            try deserializer.decrease_container_depth()
            return .missingContent
        case 5:
            try deserializer.decrease_container_depth()
            return .live
        case 6:
            try deserializer.decrease_container_depth()
            return .waiting
        case 7:
            try deserializer.decrease_container_depth()
            return .expired
        case 8:
            try deserializer.decrease_container_depth()
            return .failed
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ConnectionStatus: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ConnectionStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Text read from a recorded field, with explicit completeness.
public struct ContentText: Hashable, Equatable {
    /// Plain or authored Markdown text, without a provider JSON envelope.
    public var text: String
    /// True only when the complete source text survived preparation and this
    /// field's byte limit. Derived summaries and text without a known source
    /// field use false.
    public var complete: Bool

    public init(text: String, complete: Bool) {
        self.text = text
        self.complete = complete
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.text)
        try serializer.serialize_bool(value: self.complete)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ContentText {
        try deserializer.increase_container_depth()
        let text = try deserializer.deserialize_str()
        let complete = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return ContentText(text: text, complete: complete)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ContentText {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exact field availability; an empty byte vector is known empty content.
indirect public enum ContentValue: Hashable, Equatable {
    /// Exact verified bytes, including binary and empty content.
    case available([UInt8])
    /// Field absent or inapplicable.
    case notRecorded
    /// Referenced content has not arrived.
    case missing
    /// Bytes failed recorded address or length verification.
    case corrupt
    /// The host cannot resolve the recorded identity.
    case unresolvable

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .available(let x):
            try serializer.serialize_variant_index(value: 0)
            try serializeArray(value: x, serializer: serializer) { item, serializer in
                try serializer.serialize_u8(value: item)
            }
        case .notRecorded:
            try serializer.serialize_variant_index(value: 1)
        case .missing:
            try serializer.serialize_variant_index(value: 2)
        case .corrupt:
            try serializer.serialize_variant_index(value: 3)
        case .unresolvable:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ContentValue {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try deserializeArray(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u8()
            }
            try deserializer.decrease_container_depth()
            return .available(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .notRecorded
        case 2:
            try deserializer.decrease_container_depth()
            return .missing
        case 3:
            try deserializer.decrease_container_depth()
            return .corrupt
        case 4:
            try deserializer.decrease_container_depth()
            return .unresolvable
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ContentValue: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ContentValue {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full authorization and history context. Returning to the same context starts
/// a new request lifetime; these strings never substitute for provider grants.
public struct Context: Hashable, Equatable {
    /// Configured standalone or managed provider identity.
    public var provider: String
    /// Logical workspace, preserved across provider adoption.
    public var workspace: String
    /// Authenticated audience; never a host/device label.
    public var contributor: String
    /// Explicit logical chain binding resolved by the host.
    public var chain: String

    public init(provider: String, workspace: String, contributor: String, chain: String) {
        self.provider = provider
        self.workspace = workspace
        self.contributor = contributor
        self.chain = chain
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.provider)
        try serializer.serialize_str(value: self.workspace)
        try serializer.serialize_str(value: self.contributor)
        try serializer.serialize_str(value: self.chain)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Context {
        try deserializer.increase_container_depth()
        let provider = try deserializer.deserialize_str()
        let workspace = try deserializer.deserialize_str()
        let contributor = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return Context(provider: provider, workspace: workspace, contributor: contributor, chain: chain)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Context {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Ownership status evaluated using the provider-aligned clock.
indirect public enum ControllerAssignment: Hashable, Equatable {
    /// Ownership has not been loaded or delivery continuity was lost.
    case unknown
    /// Authority reports no current lease.
    case unassigned
    /// An authority lease is within its validity window.
    case assigned
    /// Last known lease expired; no replacement is inferred.
    case expired

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unknown:
            try serializer.serialize_variant_index(value: 0)
        case .unassigned:
            try serializer.serialize_variant_index(value: 1)
        case .assigned:
            try serializer.serialize_variant_index(value: 2)
        case .expired:
            try serializer.serialize_variant_index(value: 3)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ControllerAssignment {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unknown
        case 1:
            try deserializer.decrease_container_depth()
            return .unassigned
        case 2:
            try deserializer.decrease_container_depth()
            return .assigned
        case 3:
            try deserializer.decrease_container_depth()
            return .expired
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ControllerAssignment: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ControllerAssignment {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authority-issued controller lease. Presentation never authorizes execution.
public struct ControllerLease: Hashable, Equatable {
    /// Exact runtime holder and nonzero ownership epoch.
    public var target: ModelTarget
    /// Authority-clock acquisition time.
    public var acquiredAtMs: UInt64
    /// Exclusive authority-clock deadline.
    public var expiresAtMs: UInt64

    public init(target: ModelTarget, acquiredAtMs: UInt64, expiresAtMs: UInt64) {
        self.target = target
        self.acquiredAtMs = acquiredAtMs
        self.expiresAtMs = expiresAtMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.target.serialize(serializer: serializer)
        try serializer.serialize_u64(value: self.acquiredAtMs)
        try serializer.serialize_u64(value: self.expiresAtMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ControllerLease {
        try deserializer.increase_container_depth()
        let target = try ModelTarget.deserialize(deserializer: deserializer)
        let acquiredAtMs = try deserializer.deserialize_u64()
        let expiresAtMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return ControllerLease(target: target, acquiredAtMs: acquiredAtMs, expiresAtMs: expiresAtMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ControllerLease {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Durable controller ownership, including its retained epoch watermark.
public struct ControllerOwnership: Hashable, Equatable {
    /// Highest authority-issued epoch, retained after release.
    public var lastEpoch: UInt64
    /// At most one assigned controller; expiry cannot elect a successor.
    public var lease: ControllerLease?

    public init(lastEpoch: UInt64, lease: ControllerLease?) {
        self.lastEpoch = lastEpoch
        self.lease = lease
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u64(value: self.lastEpoch)
        try serializeOption(value: self.lease, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ControllerOwnership {
        try deserializer.increase_container_depth()
        let lastEpoch = try deserializer.deserialize_u64()
        let lease = try deserializeOption(deserializer: deserializer) { deserializer in
            try ControllerLease.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ControllerOwnership(lastEpoch: lastEpoch, lease: lease)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ControllerOwnership {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Runtime-reported controller lifecycle; leases alone cannot establish it.
indirect public enum ControllerPhase: Hashable, Equatable {
    /// No current runtime fact is available.
    case unknown
    /// Runtime is preparing the controller.
    case starting
    /// Runtime reports active controller work.
    case running
    /// Runtime reports an intentional pause.
    case paused
    /// Runtime reports the controller stopped.
    case stopped
    /// Safe runtime error message.
    case failed(String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unknown:
            try serializer.serialize_variant_index(value: 0)
        case .starting:
            try serializer.serialize_variant_index(value: 1)
        case .running:
            try serializer.serialize_variant_index(value: 2)
        case .paused:
            try serializer.serialize_variant_index(value: 3)
        case .stopped:
            try serializer.serialize_variant_index(value: 4)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 5)
            try serializer.serialize_str(value: x)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ControllerPhase {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unknown
        case 1:
            try deserializer.decrease_container_depth()
            return .starting
        case 2:
            try deserializer.decrease_container_depth()
            return .running
        case 3:
            try deserializer.decrease_container_depth()
            return .paused
        case 4:
            try deserializer.decrease_container_depth()
            return .stopped
        case 5:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ControllerPhase: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ControllerPhase {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authenticated observation belonging to one exact controller holder/epoch.
public struct ControllerRuntime: Hashable, Equatable {
    /// Runtime identity and ownership epoch that produced this observation.
    public var target: ModelTarget
    /// Runtime-observed lifecycle.
    public var phase: ControllerPhase
    /// Observation freshness and runtime reachability.
    public var health: ResourceHealth

    public init(target: ModelTarget, phase: ControllerPhase, health: ResourceHealth) {
        self.target = target
        self.phase = phase
        self.health = health
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.target.serialize(serializer: serializer)
        try self.phase.serialize(serializer: serializer)
        try self.health.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ControllerRuntime {
        try deserializer.increase_container_depth()
        let target = try ModelTarget.deserialize(deserializer: deserializer)
        let phase = try ControllerPhase.deserialize(deserializer: deserializer)
        let health = try ResourceHealth.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ControllerRuntime(target: target, phase: phase, health: health)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ControllerRuntime {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared controller display; ownership and runtime health remain separate.
public struct ControllerView: Hashable, Equatable {
    /// Last authority-confirmed lease and epoch watermark.
    public var ownership: ControllerOwnership
    /// Current interpretation of that lease.
    public var assignment: ControllerAssignment
    /// Runtime reachability, independent of assignment.
    public var availability: ResourceAvailability
    /// Current runtime phase, unknown after health/lease expiry.
    public var phase: ControllerPhase

    public init(ownership: ControllerOwnership, assignment: ControllerAssignment, availability: ResourceAvailability, phase: ControllerPhase) {
        self.ownership = ownership
        self.assignment = assignment
        self.availability = availability
        self.phase = phase
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.ownership.serialize(serializer: serializer)
        try self.assignment.serialize(serializer: serializer)
        try self.availability.serialize(serializer: serializer)
        try self.phase.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ControllerView {
        try deserializer.increase_container_depth()
        let ownership = try ControllerOwnership.deserialize(deserializer: deserializer)
        let assignment = try ControllerAssignment.deserialize(deserializer: deserializer)
        let availability = try ResourceAvailability.deserialize(deserializer: deserializer)
        let phase = try ControllerPhase.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ControllerView(ownership: ownership, assignment: assignment, availability: availability, phase: phase)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ControllerView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Kind-specific display fields; full metadata remains in the stored operation.
indirect public enum Detail: Hashable, Equatable {
    /// No additional row-level semantics.
    case other
    /// Message category and recorded lifecycle.
    case message(category: String, stage: String)
    /// A call attempt, preserving its distinct stream.
    case tool(attempt: String, channel: String, stage: String, parentCall: String?)
    /// A recorded revision or exposure observation.
    case file(path: String, revision: String?, action: String, change: String?, before: String?, after: String?, causedBy: String?)
    /// A logical relationship, independent of graph geometry and causal parents.
    case link(from: Endpoint, relation: String, to: [Endpoint])

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .other:
            try serializer.serialize_variant_index(value: 0)
        case .message(let category, let stage):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: category)
            try serializer.serialize_str(value: stage)
        case .tool(let attempt, let channel, let stage, let parentCall):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: attempt)
            try serializer.serialize_str(value: channel)
            try serializer.serialize_str(value: stage)
            try serializeOption(value: parentCall, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .file(let path, let revision, let action, let change, let before, let after, let causedBy):
            try serializer.serialize_variant_index(value: 3)
            try serializer.serialize_str(value: path)
            try serializeOption(value: revision, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
            try serializer.serialize_str(value: action)
            try serializeOption(value: change, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
            try serializeOption(value: before, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
            try serializeOption(value: after, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
            try serializeOption(value: causedBy, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .link(let from, let relation, let to):
            try serializer.serialize_variant_index(value: 4)
            try from.serialize(serializer: serializer)
            try serializer.serialize_str(value: relation)
            try serializeArray(value: to, serializer: serializer) { item, serializer in
                try item.serialize(serializer: serializer)
            }
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Detail {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .other
        case 1:
            let category = try deserializer.deserialize_str()
            let stage = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .message(category: category, stage: stage)
        case 2:
            let attempt = try deserializer.deserialize_str()
            let channel = try deserializer.deserialize_str()
            let stage = try deserializer.deserialize_str()
            let parentCall = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .tool(attempt: attempt, channel: channel, stage: stage, parentCall: parentCall)
        case 3:
            let path = try deserializer.deserialize_str()
            let revision = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            let action = try deserializer.deserialize_str()
            let change = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            let before = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            let after = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            let causedBy = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .file(path: path, revision: revision, action: action, change: change, before: before, after: after, causedBy: causedBy)
        case 4:
            let from = try Endpoint.deserialize(deserializer: deserializer)
            let relation = try deserializer.deserialize_str()
            let to = try deserializeArray(deserializer: deserializer) { deserializer in
                try Endpoint.deserialize(deserializer: deserializer)
            }
            try deserializer.decrease_container_depth()
            return .link(from: from, relation: relation, to: to)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for Detail: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Detail {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Effect batch returned to hosts, with generated deserializers.
/// Its single sequence field matches Crux's serialized request vector.
public struct EffectBatch: Hashable, Equatable {
    /// Effects to execute, including render notifications.
    public var requests: [EffectRequest]

    public init(requests: [EffectRequest]) {
        self.requests = requests
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeArray(value: self.requests, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> EffectBatch {
        try deserializer.increase_container_depth()
        let requests = try deserializeArray(deserializer: deserializer) { deserializer in
            try EffectRequest.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return EffectBatch(requests: requests)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> EffectBatch {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A host-reported operation failure suitable for presentation.
public struct EffectError: Hashable, Equatable {
    /// A host-supplied explanation, without credentials or private diagnostics.
    public var message: String

    public init(message: String) {
        self.message = message
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.message)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> EffectError {
        try deserializer.increase_container_depth()
        let message = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return EffectError(message: message)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> EffectError {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Serializable operations, without Rust continuation handles.
indirect public enum EffectFfi: Hashable, Equatable {
    /// A notification; call `view`, and do not return a response for this ID.
    case render
    /// Return a [`HostInfoResult`] for this request ID.
    case hostInfo
    /// Return a history query result for this request ID.
    case history(Query)
    /// Return a workspace result for this request ID.
    case workspace(WorkspaceOperation)
    /// Return a subscription response for this request ID.
    case subscription(SubscriptionOperation)
    /// Return a session response for this request ID.
    case session(SessionOperation)
    /// Return a projection response for this request ID.
    case projection(ProjectionQuery)
    /// Return a resource response for this request ID.
    case resource(ResourceOperation)
    /// Return a configuration response for this request ID.
    case configuration(ConfigurationOperation)
    /// Return repository details and recorded-session source records.
    case repository(RepositoryQuery)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .render:
            try serializer.serialize_variant_index(value: 0)
        case .hostInfo:
            try serializer.serialize_variant_index(value: 1)
        case .history(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .workspace(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        case .subscription(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .session(let x):
            try serializer.serialize_variant_index(value: 5)
            try x.serialize(serializer: serializer)
        case .projection(let x):
            try serializer.serialize_variant_index(value: 6)
            try x.serialize(serializer: serializer)
        case .resource(let x):
            try serializer.serialize_variant_index(value: 7)
            try x.serialize(serializer: serializer)
        case .configuration(let x):
            try serializer.serialize_variant_index(value: 8)
            try x.serialize(serializer: serializer)
        case .repository(let x):
            try serializer.serialize_variant_index(value: 9)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> EffectFfi {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .render
        case 1:
            try deserializer.decrease_container_depth()
            return .hostInfo
        case 2:
            let x = try Query.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .history(x)
        case 3:
            let x = try WorkspaceOperation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .workspace(x)
        case 4:
            let x = try SubscriptionOperation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .subscription(x)
        case 5:
            let x = try SessionOperation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .session(x)
        case 6:
            let x = try ProjectionQuery.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .projection(x)
        case 7:
            let x = try ResourceOperation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .resource(x)
        case 8:
            let x = try ConfigurationOperation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .configuration(x)
        case 9:
            let x = try RepositoryQuery.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .repository(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for EffectFfi: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> EffectFfi {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Serializable effect request; IDs are local to one live shell instance.
public struct EffectRequest: Hashable, Equatable {
    /// Echo this ID when resolving the operation; never persist or share it.
    public var id: UInt32
    /// Operation for the host adapter to execute.
    public var effect: EffectFfi

    public init(id: UInt32, effect: EffectFfi) {
        self.id = id
        self.effect = effect
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.id)
        try self.effect.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> EffectRequest {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_u32()
        let effect = try EffectFfi.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return EffectRequest(id: id, effect: effect)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> EffectRequest {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Graph endpoint identity retaining its recorded domain.
indirect public enum Endpoint: Hashable, Equatable {
    /// Physical immutable observation.
    case observation(String)
    /// Logical object.
    case item(String)
    /// Repository-scoped Git object.
    case git(repository: String, oid: String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .observation(let x):
            try serializer.serialize_variant_index(value: 0)
            try serializer.serialize_str(value: x)
        case .item(let x):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: x)
        case .git(let repository, let oid):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: repository)
            try serializer.serialize_str(value: oid)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Endpoint {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .observation(x)
        case 1:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .item(x)
        case 2:
            let repository = try deserializer.deserialize_str()
            let oid = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .git(repository: repository, oid: oid)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for Endpoint: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Endpoint {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client actions and domain events accepted by the application.
indirect public enum Event: Hashable, Equatable {
    /// Initialize the client and load host information.
    case start
    /// Route an action to the bootstrap domain.
    case bootstrap(BootstrapEvent)
    /// Route a semantic history action.
    case history(HistoryEvent)
    /// Route workspace selection, membership and peer activity actions.
    case workspace(WorkspaceEvent)
    /// Route shared joins, reconnects and subscription lifetimes.
    case subscriptions(SubscriptionEvent)
    /// Route owned/invited sessions, sharing and attributed prompts.
    case sessions(SessionEvent)
    /// Route projection selection, filtering, reads and history drill-down.
    case projections(ProjectionEvent)
    /// Route compute/provider discovery, model actions and controller state.
    case resources(ResourceEvent)
    /// Route versioned settings and agent-rule editors.
    case configuration(ConfigurationEvent)
    /// Route repository reads and recorded-session history selection.
    case repository(RepositoryEvent)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .start:
            try serializer.serialize_variant_index(value: 0)
        case .bootstrap(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .history(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .workspace(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        case .subscriptions(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .sessions(let x):
            try serializer.serialize_variant_index(value: 5)
            try x.serialize(serializer: serializer)
        case .projections(let x):
            try serializer.serialize_variant_index(value: 6)
            try x.serialize(serializer: serializer)
        case .resources(let x):
            try serializer.serialize_variant_index(value: 7)
            try x.serialize(serializer: serializer)
        case .configuration(let x):
            try serializer.serialize_variant_index(value: 8)
            try x.serialize(serializer: serializer)
        case .repository(let x):
            try serializer.serialize_variant_index(value: 9)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Event {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .start
        case 1:
            let x = try BootstrapEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .bootstrap(x)
        case 2:
            let x = try HistoryEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .history(x)
        case 3:
            let x = try WorkspaceEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .workspace(x)
        case 4:
            let x = try SubscriptionEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .subscriptions(x)
        case 5:
            let x = try SessionEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .sessions(x)
        case 6:
            let x = try ProjectionEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .projections(x)
        case 7:
            let x = try ResourceEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .resources(x)
        case 8:
            let x = try ConfigurationEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .configuration(x)
        case 9:
            let x = try RepositoryEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .repository(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for Event: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Event {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One exact field value, independently addressable for drill-down.
public struct FieldContent: Hashable, Equatable {
    /// Stored record containing this field.
    public var record: RecordRef
    /// Engine `ContentField` JSON, also used by search matches.
    public var field: String
    /// Shared-codec content-ID JSON, when the field references a blob.
    public var contentId: String?
    /// Declared blob length, when recorded.
    public var declaredLength: UInt32?
    /// Exact bytes or an explicit gap.
    public var value: ContentValue

    public init(record: RecordRef, field: String, contentId: String?, declaredLength: UInt32?, value: ContentValue) {
        self.record = record
        self.field = field
        self.contentId = contentId
        self.declaredLength = declaredLength
        self.value = value
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.record.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.field)
        try serializeOption(value: self.contentId, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.declaredLength, serializer: serializer) { value, serializer in
            try serializer.serialize_u32(value: value)
        }
        try self.value.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> FieldContent {
        try deserializer.increase_container_depth()
        let record = try RecordRef.deserialize(deserializer: deserializer)
        let field = try deserializer.deserialize_str()
        let contentId = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let declaredLength = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let value = try ContentValue.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return FieldContent(record: record, field: field, contentId: contentId, declaredLength: declaredLength, value: value)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> FieldContent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Conjunctive recorded-fact filters; an empty kind list accepts all kinds.
public struct Filter: Hashable, Equatable {
    /// Accepted activity kinds.
    public var kinds: [ActivityKind]
    /// Full logical session identity.
    public var session: String?
    /// Full recorded author identity, distinct from recorder.
    public var author: String?
    /// Full recorder identity.
    public var recorder: String?
    /// Exact decimal path identity, not a working-tree path.
    public var path: String?

    public init(kinds: [ActivityKind], session: String?, author: String?, recorder: String?, path: String?) {
        self.kinds = kinds
        self.session = session
        self.author = author
        self.recorder = recorder
        self.path = path
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeArray(value: self.kinds, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.session, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.author, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.recorder, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.path, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Filter {
        try deserializer.increase_container_depth()
        let kinds = try deserializeArray(deserializer: deserializer) { deserializer in
            try ActivityKind.deserialize(deserializer: deserializer)
        }
        let session = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let author = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let recorder = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let path = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return Filter(kinds: kinds, session: session, author: author, recorder: recorder, path: path)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Filter {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider's explicit assessment; clocks and operation-ID order cannot imply it.
indirect public enum FreshnessStatus: Hashable, Equatable {
    /// Provider has established that its declared coverage is current.
    case current
    /// Provider knows that its derivation requires rebuilding.
    case stale
    /// No currentness claim is available.
    case unknown

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .current:
            try serializer.serialize_variant_index(value: 0)
        case .stale:
            try serializer.serialize_variant_index(value: 1)
        case .unknown:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> FreshnessStatus {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .current
        case 1:
            try deserializer.decrease_container_depth()
            return .stale
        case 2:
            try deserializer.decrease_container_depth()
            return .unknown
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for FreshnessStatus: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> FreshnessStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A recorded Git author in the declared bounded commit history.
public struct GitAuthor: Hashable, Equatable {
    /// Author name recorded in commits, without identity merging.
    public var name: String
    /// Author email recorded in commits.
    public var email: String
    /// Commits in this read, not a repository-wide total.
    public var commits: UInt32

    public init(name: String, email: String, commits: UInt32) {
        self.name = name
        self.email = email
        self.commits = commits
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_str(value: self.email)
        try serializer.serialize_u32(value: self.commits)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> GitAuthor {
        try deserializer.increase_container_depth()
        let name = try deserializer.deserialize_str()
        let email = try deserializer.deserialize_str()
        let commits = try deserializer.deserialize_u32()
        try deserializer.decrease_container_depth()
        return GitAuthor(name: name, email: email, commits: commits)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> GitAuthor {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// The selected checkout, read locally without fetching or changing Git state.
public struct GitCheckout: Hashable, Equatable {
    /// Resolved repository top-level directory.
    public var root: String
    /// Checkout-specific Git directory, distinct in linked worktrees.
    public var gitDirectory: String
    /// Shared Git directory, when linked worktrees share objects and refs.
    public var commonDirectory: String
    /// Current branch; absent for a detached HEAD.
    public var branch: String?
    /// Full commit ID; absent on an unborn branch.
    public var head: String?
    /// Chosen branch remote or `origin`, if configured.
    public var remoteName: String?
    /// Sanitized remote location with user information and query removed.
    public var remote: String?
    /// Worktree counts, absent if the bounded status read failed.
    public var status: WorktreeStatus?

    public init(root: String, gitDirectory: String, commonDirectory: String, branch: String?, head: String?, remoteName: String?, remote: String?, status: WorktreeStatus?) {
        self.root = root
        self.gitDirectory = gitDirectory
        self.commonDirectory = commonDirectory
        self.branch = branch
        self.head = head
        self.remoteName = remoteName
        self.remote = remote
        self.status = status
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.root)
        try serializer.serialize_str(value: self.gitDirectory)
        try serializer.serialize_str(value: self.commonDirectory)
        try serializeOption(value: self.branch, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.head, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.remoteName, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.remote, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.status, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> GitCheckout {
        try deserializer.increase_container_depth()
        let root = try deserializer.deserialize_str()
        let gitDirectory = try deserializer.deserialize_str()
        let commonDirectory = try deserializer.deserialize_str()
        let branch = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let head = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let remoteName = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let remote = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let status = try deserializeOption(deserializer: deserializer) { deserializer in
            try WorktreeStatus.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return GitCheckout(root: root, gitDirectory: gitDirectory, commonDirectory: commonDirectory, branch: branch, head: head, remoteName: remoteName, remote: remote, status: status)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> GitCheckout {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A GitHub account listed by a contributor or collaborator endpoint.
public struct GithubPerson: Hashable, Equatable {
    /// Stable numeric GitHub account identity represented as text.
    public var id: String
    /// Supplied account login.
    public var login: String
    /// HTTPS account page.
    public var url: String
    /// Supplied contribution count, distinct from live activity.
    public var contributions: UInt32?
    /// GitHub repository role, never an Idle access grant.
    public var role: String?

    public init(id: String, login: String, url: String, contributions: UInt32?, role: String?) {
        self.id = id
        self.login = login
        self.url = url
        self.contributions = contributions
        self.role = role
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.login)
        try serializer.serialize_str(value: self.url)
        try serializeOption(value: self.contributions, serializer: serializer) { value, serializer in
            try serializer.serialize_u32(value: value)
        }
        try serializeOption(value: self.role, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> GithubPerson {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let login = try deserializer.deserialize_str()
        let url = try deserializer.deserialize_str()
        let contributions = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let role = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return GithubPerson(id: id, login: login, url: url, contributions: contributions, role: role)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> GithubPerson {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// GitHub repository metadata; no Idle permissions are derived from it.
public struct GithubRepository: Hashable, Equatable {
    /// Canonical owner and repository name supplied by GitHub.
    public var fullName: String
    /// HTTPS repository page.
    public var url: String
    /// Supplied short description.
    public var description: String?
    /// Default branch supplied by GitHub.
    public var defaultBranch: String
    /// Repository visibility supplied by GitHub.
    public var visibility: String

    public init(fullName: String, url: String, description: String?, defaultBranch: String, visibility: String) {
        self.fullName = fullName
        self.url = url
        self.description = description
        self.defaultBranch = defaultBranch
        self.visibility = visibility
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.fullName)
        try serializer.serialize_str(value: self.url)
        try serializeOption(value: self.description, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_str(value: self.defaultBranch)
        try serializer.serialize_str(value: self.visibility)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> GithubRepository {
        try deserializer.increase_container_depth()
        let fullName = try deserializer.deserialize_str()
        let url = try deserializer.deserialize_str()
        let description = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let defaultBranch = try deserializer.deserialize_str()
        let visibility = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return GithubRepository(fullName: fullName, url: url, description: description, defaultBranch: defaultBranch, visibility: visibility)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> GithubRepository {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client history actions, with results accepted only through Crux continuations.
indirect public enum HistoryEvent: Hashable, Equatable {
    /// Select a chain and begin a fresh history scan; another chain clears caches.
    case connect(String)
    /// Detach from the chain and clear all chain-scoped state.
    case disconnect
    /// Apply conjunctive recorded-fact filters and restart history/search scans.
    case setFilter(Filter)
    /// Load the next candidate page, or retry a failed page.
    case loadMore
    /// Start an exact literal search. Empty text clears the search session.
    case search(String)
    /// Continue search through candidate pages, including pages without matches.
    case searchMore
    /// Move the match cursor with wrapping, selecting the stable destination.
    case navigateMatch(Int32)
    /// Select an item or observation, resolving an omitted item when known.
    case select(Selected)
    /// Clear selection without discarding cached observations.
    case clearSelection
    /// Toggle disclosure by logical identity. Expanding begins an item scan.
    case toggleDisclosure(String)
    /// Continue or retry the bounded scan of all observations for an item.
    case loadItem(String)
    /// Load an operation's records/content, retry a failure, or refresh late content.
    case loadOperationDetails(operation: String, refresh: Bool)
    /// Re-scan from the beginning, retaining selection and disclosure identities.
    case refresh
    /// Request a host-native action using an operation ID and stored-record digest.
    case `open`(record: RecordRef, target: OpenTarget)
    /// Retire in-flight reads when a transport closes, preserving visible state.
    case suspend
    /// Read a fresh snapshot on a new connection, preserving interaction state.
    case reconnect
    /// Indexed Activity editor and sidebar actions.
    case timeline(TimelineEvent)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try serializer.serialize_str(value: x)
        case .disconnect:
            try serializer.serialize_variant_index(value: 1)
        case .setFilter(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .loadMore:
            try serializer.serialize_variant_index(value: 3)
        case .search(let x):
            try serializer.serialize_variant_index(value: 4)
            try serializer.serialize_str(value: x)
        case .searchMore:
            try serializer.serialize_variant_index(value: 5)
        case .navigateMatch(let x):
            try serializer.serialize_variant_index(value: 6)
            try serializer.serialize_i32(value: x)
        case .select(let x):
            try serializer.serialize_variant_index(value: 7)
            try x.serialize(serializer: serializer)
        case .clearSelection:
            try serializer.serialize_variant_index(value: 8)
        case .toggleDisclosure(let x):
            try serializer.serialize_variant_index(value: 9)
            try serializer.serialize_str(value: x)
        case .loadItem(let x):
            try serializer.serialize_variant_index(value: 10)
            try serializer.serialize_str(value: x)
        case .loadOperationDetails(let operation, let refresh):
            try serializer.serialize_variant_index(value: 11)
            try serializer.serialize_str(value: operation)
            try serializer.serialize_bool(value: refresh)
        case .refresh:
            try serializer.serialize_variant_index(value: 12)
        case .`open`(let record, let target):
            try serializer.serialize_variant_index(value: 13)
            try record.serialize(serializer: serializer)
            try target.serialize(serializer: serializer)
        case .suspend:
            try serializer.serialize_variant_index(value: 14)
        case .reconnect:
            try serializer.serialize_variant_index(value: 15)
        case .timeline(let x):
            try serializer.serialize_variant_index(value: 16)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> HistoryEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .disconnect
        case 2:
            let x = try Filter.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .setFilter(x)
        case 3:
            try deserializer.decrease_container_depth()
            return .loadMore
        case 4:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .search(x)
        case 5:
            try deserializer.decrease_container_depth()
            return .searchMore
        case 6:
            let x = try deserializer.deserialize_i32()
            try deserializer.decrease_container_depth()
            return .navigateMatch(x)
        case 7:
            let x = try Selected.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .select(x)
        case 8:
            try deserializer.decrease_container_depth()
            return .clearSelection
        case 9:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .toggleDisclosure(x)
        case 10:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .loadItem(x)
        case 11:
            let operation = try deserializer.deserialize_str()
            let refresh = try deserializer.deserialize_bool()
            try deserializer.decrease_container_depth()
            return .loadOperationDetails(operation: operation, refresh: refresh)
        case 12:
            try deserializer.decrease_container_depth()
            return .refresh
        case 13:
            let record = try RecordRef.deserialize(deserializer: deserializer)
            let target = try OpenTarget.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .`open`(record: record, target: target)
        case 14:
            try deserializer.decrease_container_depth()
            return .suspend
        case 15:
            try deserializer.decrease_container_depth()
            return .reconnect
        case 16:
            let x = try TimelineEvent.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .timeline(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for HistoryEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> HistoryEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A page retains its candidate cursor even when filtering produced no rows.
public struct HistoryPage: Hashable, Equatable {
    /// Full observations in engine query order.
    public var observations: [Observation]
    /// Last inspected observation when further candidates remain.
    public var nextAfter: String?
    /// Candidate count, not a count of logical items.
    public var scanned: UInt32

    public init(observations: [Observation], nextAfter: String?, scanned: UInt32) {
        self.observations = observations
        self.nextAfter = nextAfter
        self.scanned = scanned
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeArray(value: self.observations, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.nextAfter, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_u32(value: self.scanned)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> HistoryPage {
        try deserializer.increase_container_depth()
        let observations = try deserializeArray(deserializer: deserializer) { deserializer in
            try Observation.deserialize(deserializer: deserializer)
        }
        let nextAfter = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let scanned = try deserializer.deserialize_u32()
        try deserializer.decrease_container_depth()
        return HistoryPage(observations: observations, nextAfter: nextAfter, scanned: scanned)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> HistoryPage {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// The complete history surface state for one client.
public struct HistoryViewModel: Hashable, Equatable {
    /// Indexed Activity editor and sidebar windows.
    public var timeline: TimelineViewModel
    /// State of the atomic replacement read; cached data stays visible while loading.
    public var reconciliation: RequestState
    /// Selected logical chain binding.
    public var chain: String?
    /// Current recorded-fact filters.
    public var filter: Filter
    /// Stable interaction selection across pages, filters and refreshes.
    public var selected: Selected
    /// Expanded logical items, independent of mounting and coordinates.
    public var expanded: [String]
    /// Items encountered in this history scan, in first-encounter engine order.
    public var items: [ItemView]
    /// Selected item remains available even when it is outside the filtered page.
    public var selectedItem: ItemView?
    /// Bounded history scan status.
    public var paging: Paging
    /// Independent search session and cursor.
    public var search: SearchView
    /// Cached record/content lookups, keyed by operation ID.
    public var operationDetails: [OperationDetailsView]
    /// Most recent native-open action status.
    public var `open`: RequestState
    /// Bounded cache status; evicted observations can be loaded again by item.
    public var cache: CacheStatus

    public init(timeline: TimelineViewModel, reconciliation: RequestState, chain: String?, filter: Filter, selected: Selected, expanded: [String], items: [ItemView], selectedItem: ItemView?, paging: Paging, search: SearchView, operationDetails: [OperationDetailsView], `open`: RequestState, cache: CacheStatus) {
        self.timeline = timeline
        self.reconciliation = reconciliation
        self.chain = chain
        self.filter = filter
        self.selected = selected
        self.expanded = expanded
        self.items = items
        self.selectedItem = selectedItem
        self.paging = paging
        self.search = search
        self.operationDetails = operationDetails
        self.`open` = `open`
        self.cache = cache
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.timeline.serialize(serializer: serializer)
        try self.reconciliation.serialize(serializer: serializer)
        try serializeOption(value: self.chain, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.filter.serialize(serializer: serializer)
        try self.selected.serialize(serializer: serializer)
        try serializeArray(value: self.expanded, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.items, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.selectedItem, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.paging.serialize(serializer: serializer)
        try self.search.serialize(serializer: serializer)
        try serializeArray(value: self.operationDetails, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.`open`.serialize(serializer: serializer)
        try self.cache.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> HistoryViewModel {
        try deserializer.increase_container_depth()
        let timeline = try TimelineViewModel.deserialize(deserializer: deserializer)
        let reconciliation = try RequestState.deserialize(deserializer: deserializer)
        let chain = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let filter = try Filter.deserialize(deserializer: deserializer)
        let selected = try Selected.deserialize(deserializer: deserializer)
        let expanded = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let items = try deserializeArray(deserializer: deserializer) { deserializer in
            try ItemView.deserialize(deserializer: deserializer)
        }
        let selectedItem = try deserializeOption(deserializer: deserializer) { deserializer in
            try ItemView.deserialize(deserializer: deserializer)
        }
        let paging = try Paging.deserialize(deserializer: deserializer)
        let search = try SearchView.deserialize(deserializer: deserializer)
        let operationDetails = try deserializeArray(deserializer: deserializer) { deserializer in
            try OperationDetailsView.deserialize(deserializer: deserializer)
        }
        let `open` = try RequestState.deserialize(deserializer: deserializer)
        let cache = try CacheStatus.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return HistoryViewModel(timeline: timeline, reconciliation: reconciliation, chain: chain, filter: filter, selected: selected, expanded: expanded, items: items, selectedItem: selectedItem, paging: paging, search: search, operationDetails: operationDetails, open: `open`, cache: cache)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> HistoryViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Information supplied by the embedding client, not inferred by the core.
public struct HostInfo: Hashable, Equatable {
    /// Human-readable client name, for example `Idle Web`.
    public var name: String
    /// Host application version, independent of the app-core protocol version.
    public var version: String

    public init(name: String, version: String) {
        self.name = name
        self.version = version
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_str(value: self.version)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> HostInfo {
        try deserializer.increase_container_depth()
        let name = try deserializer.deserialize_str()
        let version = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return HostInfo(name: name, version: version)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> HostInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Named wire result with generated serializers in shells.
/// Facet's generator needs an explicit enum; its layout matches [`HostInfoResult`].
indirect public enum HostInfoResponse: Hashable, Equatable {
    /// The host supplied its information.
    case ok(HostInfo)
    /// A presentable host failure.
    case err(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> HostInfoResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try HostInfo.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for HostInfoResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> HostInfoResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A logical item's loaded candidate window, rescanned from the beginning.
public struct ItemScan: Hashable, Equatable {
    /// Full logical item identity.
    public var item: String
    /// Number of bounded pages to replace, stopping early at the end of history.
    public var pages: UInt32

    public init(item: String, pages: UInt32) {
        self.item = item
        self.pages = pages
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.item)
        try serializer.serialize_u32(value: self.pages)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ItemScan {
        try deserializer.increase_container_depth()
        let item = try deserializer.deserialize_str()
        let pages = try deserializer.deserialize_u32()
        try deserializer.decrease_container_depth()
        return ItemScan(item: item, pages: pages)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ItemScan {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Replacement candidate pages for one requested logical item.
public struct ItemSnapshot: Hashable, Equatable {
    /// Requested item identity.
    public var item: String
    /// Ordered candidate pages from the same refreshed index.
    public var pages: [HistoryPage]

    public init(item: String, pages: [HistoryPage]) {
        self.item = item
        self.pages = pages
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.item)
        try serializeArray(value: self.pages, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ItemSnapshot {
        try deserializer.increase_container_depth()
        let item = try deserializer.deserialize_str()
        let pages = try deserializeArray(deserializer: deserializer) { deserializer in
            try HistoryPage.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ItemSnapshot(item: item, pages: pages)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ItemSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One logical object and all of its currently cached observations.
public struct ItemView: Hashable, Equatable {
    /// Full logical identity; never a title, index or shortened hash.
    public var key: String
    /// All cached immutable observations, without choosing a latest hash.
    public var observations: [ObservationView]
    /// Reconstructed message blocks and distinct tool attempts/channels.
    public var blocks: [BlockView]
    /// Whether the client expanded this item.
    public var expanded: Bool
    /// Explicit full-item scan progress; loading a page does not establish completeness.
    public var paging: Paging

    public init(key: String, observations: [ObservationView], blocks: [BlockView], expanded: Bool, paging: Paging) {
        self.key = key
        self.observations = observations
        self.blocks = blocks
        self.expanded = expanded
        self.paging = paging
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.key)
        try serializeArray(value: self.observations, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.blocks, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.serialize_bool(value: self.expanded)
        try self.paging.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ItemView {
        try deserializer.increase_container_depth()
        let key = try deserializer.deserialize_str()
        let observations = try deserializeArray(deserializer: deserializer) { deserializer in
            try ObservationView.deserialize(deserializer: deserializer)
        }
        let blocks = try deserializeArray(deserializer: deserializer) { deserializer in
            try BlockView.deserialize(deserializer: deserializer)
        }
        let expanded = try deserializer.deserialize_bool()
        let paging = try Paging.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ItemView(key: key, observations: observations, blocks: blocks, expanded: expanded, paging: paging)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ItemView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Common state for a domain's asynchronously loaded value.
indirect public enum LoadState: Hashable, Equatable {
    /// No load has been requested.
    case idle
    /// An operation is awaiting its host result.
    case loading
    /// The host supplied the requested value.
    case ready(HostInfo)
    /// The host reported a failure; the domain can offer a retry.
    case failed(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> LoadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            let x = try HostInfo.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ready(x)
        case 3:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for LoadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> LoadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Half-open byte offsets in one recorded field, not UTF-16 or rendered offsets.
public struct MatchRange: Hashable, Equatable {
    /// Engine `ContentField` JSON, preserving indexed field selectors.
    public var field: String
    /// Inclusive byte offset.
    public var start: UInt64
    /// Exclusive byte offset.
    public var end: UInt64

    public init(field: String, start: UInt64, end: UInt64) {
        self.field = field
        self.start = start
        self.end = end
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.field)
        try serializer.serialize_u64(value: self.start)
        try serializer.serialize_u64(value: self.end)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> MatchRange {
        try deserializer.increase_container_depth()
        let field = try deserializer.deserialize_str()
        let start = try deserializer.deserialize_u64()
        let end = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return MatchRange(field: field, start: start, end: end)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> MatchRange {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One search destination identified by logical object and stored-record reference.
public struct MatchView: Hashable, Equatable {
    /// Stable logical target.
    public var item: String
    /// Supporting observation and encoding.
    public var record: RecordRef
    /// Exact field byte offsets for client highlighting.
    public var fields: [MatchRange]

    public init(item: String, record: RecordRef, fields: [MatchRange]) {
        self.item = item
        self.record = record
        self.fields = fields
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.item)
        try self.record.serialize(serializer: serializer)
        try serializeArray(value: self.fields, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> MatchView {
        try deserializer.increase_container_depth()
        let item = try deserializer.deserialize_str()
        let record = try RecordRef.deserialize(deserializer: deserializer)
        let fields = try deserializeArray(deserializer: deserializer) { deserializer in
            try MatchRange.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return MatchView(item: item, record: record, fields: fields)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> MatchView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One contributor's membership in the enclosing workspace.
public struct MemberInfo: Hashable, Equatable {
    /// Human or service identity, distinct from host and session owners.
    public var contributorId: String
    /// Presentation label; falls back to the ID when directory metadata is absent.
    public var displayName: String
    /// Authority-assigned membership revision.
    public var revision: UInt64
    /// Workspace metadata role.
    public var role: MemberRole
    /// Current membership state.
    public var status: MemberStatus

    public init(contributorId: String, displayName: String, revision: UInt64, role: MemberRole, status: MemberStatus) {
        self.contributorId = contributorId
        self.displayName = displayName
        self.revision = revision
        self.role = role
        self.status = status
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.displayName)
        try serializer.serialize_u64(value: self.revision)
        try self.role.serialize(serializer: serializer)
        try self.status.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> MemberInfo {
        try deserializer.increase_container_depth()
        let contributorId = try deserializer.deserialize_str()
        let displayName = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let role = try MemberRole.deserialize(deserializer: deserializer)
        let status = try MemberStatus.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return MemberInfo(contributorId: contributorId, displayName: displayName, revision: revision, role: role, status: status)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> MemberInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Metadata role only; no role grants compute, model or session access.
indirect public enum MemberRole: Hashable, Equatable {
    /// Workspace owner.
    case owner
    /// Membership/configuration administrator.
    case admin
    /// Workspace participant.
    case member
    /// Read-only observer.
    case viewer

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .owner:
            try serializer.serialize_variant_index(value: 0)
        case .admin:
            try serializer.serialize_variant_index(value: 1)
        case .member:
            try serializer.serialize_variant_index(value: 2)
        case .viewer:
            try serializer.serialize_variant_index(value: 3)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> MemberRole {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .owner
        case 1:
            try deserializer.decrease_container_depth()
            return .admin
        case 2:
            try deserializer.decrease_container_depth()
            return .member
        case 3:
            try deserializer.decrease_container_depth()
            return .viewer
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for MemberRole: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> MemberRole {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Membership is independent of whether a contributor is online.
indirect public enum MemberStatus: Hashable, Equatable {
    /// Current membership, still subject to resource grants.
    case active
    /// Membership has been revoked; peer activity is suppressed.
    case revoked

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .active:
            try serializer.serialize_variant_index(value: 0)
        case .revoked:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> MemberStatus {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .active
        case 1:
            try deserializer.decrease_container_depth()
            return .revoked
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for MemberStatus: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> MemberStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Member identity combined with fresh, workspace-scoped observations.
public struct MemberView: Hashable, Equatable {
    /// Membership facts, including role and revocation.
    public var member: MemberInfo
    /// Online takes precedence over away, then explicitly offline, then unknown.
    public var presence: PresenceStatus
    /// Unexpired online/away connections only; offline/unknown locations are hidden.
    public var connections: [PresenceEntry]

    public init(member: MemberInfo, presence: PresenceStatus, connections: [PresenceEntry]) {
        self.member = member
        self.presence = presence
        self.connections = connections
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.member.serialize(serializer: serializer)
        try self.presence.serialize(serializer: serializer)
        try serializeArray(value: self.connections, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> MemberView {
        try deserializer.increase_container_depth()
        let member = try MemberInfo.deserialize(deserializer: deserializer)
        let presence = try PresenceStatus.deserialize(deserializer: deserializer)
        let connections = try deserializeArray(deserializer: deserializer) { deserializer in
            try PresenceEntry.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return MemberView(member: member, presence: presence, connections: connections)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> MemberView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Published model modality.
indirect public enum ModelFeature: Hashable, Equatable {
    /// Text generation.
    case text
    /// Tool calling.
    case tools
    /// Image input.
    case images

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .text:
            try serializer.serialize_variant_index(value: 0)
        case .tools:
            try serializer.serialize_variant_index(value: 1)
        case .images:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelFeature {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .text
        case 1:
            try deserializer.decrease_container_depth()
            return .tools
        case 2:
            try deserializer.decrease_container_depth()
            return .images
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ModelFeature: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelFeature {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full model key; model IDs alone are not unique across providers.
public struct ModelKey: Hashable, Equatable {
    /// Publishing provider.
    public var providerId: String
    /// Model identity within that provider.
    public var modelId: String

    public init(providerId: String, modelId: String) {
        self.providerId = providerId
        self.modelId = modelId
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.providerId)
        try serializer.serialize_str(value: self.modelId)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelKey {
        try deserializer.increase_container_depth()
        let providerId = try deserializer.deserialize_str()
        let modelId = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return ModelKey(providerId: providerId, modelId: modelId)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelKey {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One supported runtime installation option; never an arbitrary URL or command.
public struct ModelPackage: Hashable, Equatable {
    /// Package identity understood by this runtime.
    public var packageId: String
    /// User-visible model/package label.
    public var name: String
    /// Host on which installation and serving will occur.
    public var hostId: String
    /// Runtime implementing this supported installation path.
    public var runtimeId: String

    public init(packageId: String, name: String, hostId: String, runtimeId: String) {
        self.packageId = packageId
        self.name = name
        self.hostId = hostId
        self.runtimeId = runtimeId
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.packageId)
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_str(value: self.hostId)
        try serializer.serialize_str(value: self.runtimeId)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelPackage {
        try deserializer.increase_container_depth()
        let packageId = try deserializer.deserialize_str()
        let name = try deserializer.deserialize_str()
        let hostId = try deserializer.deserialize_str()
        let runtimeId = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return ModelPackage(packageId: packageId, name: name, hostId: hostId, runtimeId: runtimeId)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelPackage {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Supported package and whether its host currently permits installation.
public struct ModelPackageView: Hashable, Equatable {
    /// Runtime-supplied installation option.
    public var packageInfo: ModelPackage
    /// True only while compute grants, health and runtime support permit an attempt.
    public var canInstall: Bool

    public init(packageInfo: ModelPackage, canInstall: Bool) {
        self.packageInfo = packageInfo
        self.canInstall = canInstall
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.packageInfo.serialize(serializer: serializer)
        try serializer.serialize_bool(value: self.canInstall)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelPackageView {
        try deserializer.increase_container_depth()
        let packageInfo = try ModelPackage.deserialize(deserializer: deserializer)
        let canInstall = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return ModelPackageView(packageInfo: packageInfo, canInstall: canInstall)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelPackageView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider publication scoped to the enclosing workspace.
public struct ModelProviderInfo: Hashable, Equatable {
    /// Provider identity, reusable in other workspaces.
    public var id: String
    /// Actual provider owner.
    public var owner: String
    /// Display label.
    public var name: String
    /// Workspace publication revision.
    public var revision: UInt64
    /// External API or local serving runtime.
    public var kind: ModelProviderKind
    /// Last reported serving health.
    public var health: ResourceHealth

    public init(id: String, owner: String, name: String, revision: UInt64, kind: ModelProviderKind, health: ResourceHealth) {
        self.id = id
        self.owner = owner
        self.name = name
        self.revision = revision
        self.kind = kind
        self.health = health
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.owner)
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_u64(value: self.revision)
        try self.kind.serialize(serializer: serializer)
        try self.health.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelProviderInfo {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let owner = try deserializer.deserialize_str()
        let name = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let kind = try ModelProviderKind.deserialize(deserializer: deserializer)
        let health = try ResourceHealth.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ModelProviderInfo(id: id, owner: owner, name: name, revision: revision, kind: kind, health: health)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelProviderInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Model provider origin. Local serving needs no external-provider sign-in.
indirect public enum ModelProviderKind: Hashable, Equatable {
    /// External API; its adapter owns credentials.
    case external
    /// Runtime serving models on a published compute host.
    case local(hostId: String, runtimeId: String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .external:
            try serializer.serialize_variant_index(value: 0)
        case .local(let hostId, let runtimeId):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: hostId)
            try serializer.serialize_str(value: runtimeId)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelProviderKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .external
        case 1:
            let hostId = try deserializer.deserialize_str()
            let runtimeId = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .local(hostId: hostId, runtimeId: runtimeId)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ModelProviderKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelProviderKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider row; credentials and managed sign-in are not part of this state.
public struct ModelProviderView: Hashable, Equatable {
    /// Workspace publication.
    public var provider: ModelProviderInfo
    /// Effective provider and, for local serving, compute health.
    public var availability: ResourceAvailability
    /// Independent provider actions supported by the connected runtime.
    public var actions: [ResourcePermission]

    public init(provider: ModelProviderInfo, availability: ResourceAvailability, actions: [ResourcePermission]) {
        self.provider = provider
        self.availability = availability
        self.actions = actions
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.provider.serialize(serializer: serializer)
        try self.availability.serialize(serializer: serializer)
        try serializeArray(value: self.actions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelProviderView {
        try deserializer.increase_container_depth()
        let provider = try ModelProviderInfo.deserialize(deserializer: deserializer)
        let availability = try ResourceAvailability.deserialize(deserializer: deserializer)
        let actions = try deserializeArray(deserializer: deserializer) { deserializer in
            try ResourcePermission.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ModelProviderView(provider: provider, availability: availability, actions: actions)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelProviderView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Runtime-reported model choice and permission to attempt a new selection.
public struct ModelSelection: Hashable, Equatable {
    /// Exact runtime/host/session binding.
    public var target: ModelTarget
    /// Last runtime-confirmed choice. Pending actions do not replace it.
    public var selected: ModelKey?
    /// Runtime-supplied ability for this contributor to attempt a selection.
    public var capability: ResourceCapability

    public init(target: ModelTarget, selected: ModelKey?, capability: ResourceCapability) {
        self.target = target
        self.selected = selected
        self.capability = capability
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.target.serialize(serializer: serializer)
        try serializeOption(value: self.selected, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.capability.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelSelection {
        try deserializer.increase_container_depth()
        let target = try ModelTarget.deserialize(deserializer: deserializer)
        let selected = try deserializeOption(deserializer: deserializer) { deserializer in
            try ModelKey.deserialize(deserializer: deserializer)
        }
        let capability = try ResourceCapability.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ModelSelection(target: target, selected: selected, capability: capability)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelSelection {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exact runtime target for a model choice, separate from its provider host.
public struct ModelTarget: Hashable, Equatable {
    /// Runtime session whose model will change.
    public var sessionId: String
    /// Host executing that session.
    public var hostId: String
    /// Runtime responsible for authorizing and confirming the choice.
    public var runtimeId: String
    /// Current ownership epoch for Control, absent for runner sessions.
    public var controlEpoch: UInt64?

    public init(sessionId: String, hostId: String, runtimeId: String, controlEpoch: UInt64?) {
        self.sessionId = sessionId
        self.hostId = hostId
        self.runtimeId = runtimeId
        self.controlEpoch = controlEpoch
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.sessionId)
        try serializer.serialize_str(value: self.hostId)
        try serializer.serialize_str(value: self.runtimeId)
        try serializeOption(value: self.controlEpoch, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ModelTarget {
        try deserializer.increase_container_depth()
        let sessionId = try deserializer.deserialize_str()
        let hostId = try deserializer.deserialize_str()
        let runtimeId = try deserializer.deserialize_str()
        let controlEpoch = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        try deserializer.decrease_container_depth()
        return ModelTarget(sessionId: sessionId, hostId: hostId, runtimeId: runtimeId, controlEpoch: controlEpoch)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ModelTarget {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared navigation destinations; renderers choose their visual arrangement.
indirect public enum NavigationSection: Hashable, Equatable {
    /// Workspace and repository overview.
    case workspace
    /// Members and their reported activity.
    case members
    /// Owned and invited sessions, including Control.
    case sessions
    /// Workspace projections.
    case projections
    /// Published compute hosts.
    case computeHosts
    /// Published model providers.
    case modelProviders
    /// History of the selected logical chain.
    case activity
    /// General workspace settings.
    case settings
    /// Agent rules, kept separate from settings.
    case agentRules

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .workspace:
            try serializer.serialize_variant_index(value: 0)
        case .members:
            try serializer.serialize_variant_index(value: 1)
        case .sessions:
            try serializer.serialize_variant_index(value: 2)
        case .projections:
            try serializer.serialize_variant_index(value: 3)
        case .computeHosts:
            try serializer.serialize_variant_index(value: 4)
        case .modelProviders:
            try serializer.serialize_variant_index(value: 5)
        case .activity:
            try serializer.serialize_variant_index(value: 6)
        case .settings:
            try serializer.serialize_variant_index(value: 7)
        case .agentRules:
            try serializer.serialize_variant_index(value: 8)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> NavigationSection {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .workspace
        case 1:
            try deserializer.decrease_container_depth()
            return .members
        case 2:
            try deserializer.decrease_container_depth()
            return .sessions
        case 3:
            try deserializer.decrease_container_depth()
            return .projections
        case 4:
            try deserializer.decrease_container_depth()
            return .computeHosts
        case 5:
            try deserializer.decrease_container_depth()
            return .modelProviders
        case 6:
            try deserializer.decrease_container_depth()
            return .activity
        case 7:
            try deserializer.decrease_container_depth()
            return .settings
        case 8:
            try deserializer.decrease_container_depth()
            return .agentRules
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for NavigationSection: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> NavigationSection {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Lossless engine observation using `EditChain`'s shared text/binary JSON codecs.
public struct Observation: Hashable, Equatable {
    /// Original encoding's stable reference.
    public var record: RecordRef
    /// Complete `editchain_core::Op` JSON, not display-op or CLI scan output.
    /// This transport representation is distinct from the original encoding.
    public var operationJson: [UInt8]

    public init(record: RecordRef, operationJson: [UInt8]) {
        self.record = record
        self.operationJson = operationJson
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.record.serialize(serializer: serializer)
        try serializeArray(value: self.operationJson, serializer: serializer) { item, serializer in
            try serializer.serialize_u8(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Observation {
        try deserializer.increase_container_depth()
        let record = try RecordRef.deserialize(deserializer: deserializer)
        let operationJson = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u8()
        }
        try deserializer.decrease_container_depth()
        return Observation(record: record, operationJson: operationJson)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Observation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One observation's author, recorder, causal links and stored-record reference.
public struct ObservationView: Hashable, Equatable {
    /// Stable reference to the exact underlying record.
    public var record: RecordRef
    /// Logical object updated by this observation.
    public var item: String
    /// Recorded category or explicit unsupported/initialization marker.
    public var kind: ActivityKind
    /// Recorded author, if known.
    public var author: String?
    /// Capturing integration, if known.
    public var recorder: String?
    /// Explicit session binding.
    public var session: String?
    /// Explicit turn binding.
    public var turn: String?
    /// Recorded wall time, not inferred import time.
    public var timeMs: UInt64?
    /// Recorded sequence within a recorder, never inferred from hashes.
    public var sequence: UInt64?
    /// All physical causal parents, including beyond the legacy two-parent envelope.
    public var parents: [String]
    /// Logical causes remain distinct from physical parents and Links.
    public var causes: [String]
    /// Original input operation referenced by a converter.
    public var original: String?
    /// Converter identity retained when an Original is referenced.
    public var converter: String?
    /// Old address retained by a physical schema conversion.
    public var legacy: String?
    /// Typed data needed by message, tool, revision and graph detail surfaces.
    public var detail: Detail
    /// Display preview with an explicit size limit; full content is loaded separately.
    public var preview: ContentText?
    /// Invalid, missing or quarantined records associated with this observation.
    public var problem: String?

    public init(record: RecordRef, item: String, kind: ActivityKind, author: String?, recorder: String?, session: String?, turn: String?, timeMs: UInt64?, sequence: UInt64?, parents: [String], causes: [String], original: String?, converter: String?, legacy: String?, detail: Detail, preview: ContentText?, problem: String?) {
        self.record = record
        self.item = item
        self.kind = kind
        self.author = author
        self.recorder = recorder
        self.session = session
        self.turn = turn
        self.timeMs = timeMs
        self.sequence = sequence
        self.parents = parents
        self.causes = causes
        self.original = original
        self.converter = converter
        self.legacy = legacy
        self.detail = detail
        self.preview = preview
        self.problem = problem
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.record.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.item)
        try self.kind.serialize(serializer: serializer)
        try serializeOption(value: self.author, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.recorder, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.session, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.turn, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.timeMs, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeOption(value: self.sequence, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeArray(value: self.parents, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.causes, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeOption(value: self.original, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.converter, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.legacy, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.detail.serialize(serializer: serializer)
        try serializeOption(value: self.preview, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.problem, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ObservationView {
        try deserializer.increase_container_depth()
        let record = try RecordRef.deserialize(deserializer: deserializer)
        let item = try deserializer.deserialize_str()
        let kind = try ActivityKind.deserialize(deserializer: deserializer)
        let author = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let recorder = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let session = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let turn = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let timeMs = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let sequence = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let parents = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let causes = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let original = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let converter = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let legacy = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let detail = try Detail.deserialize(deserializer: deserializer)
        let preview = try deserializeOption(deserializer: deserializer) { deserializer in
            try ContentText.deserialize(deserializer: deserializer)
        }
        let problem = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return ObservationView(record: record, item: item, kind: kind, author: author, recorder: recorder, session: session, turn: turn, timeMs: timeMs, sequence: sequence, parents: parents, causes: causes, original: original, converter: converter, legacy: legacy, detail: detail, preview: preview, problem: problem)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ObservationView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Native content action. Hosts report unavailable capabilities as errors.
indirect public enum OpenTarget: Hashable, Equatable {
    /// Exact retained operation encoding.
    case record
    /// Exact captured Original linked by this observation.
    case original
    /// Recorded file revision.
    case file
    /// Recorded before/after comparison.
    case diff
    /// Formatted decoded operation in a read-only JSON document.
    case operationJson

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .record:
            try serializer.serialize_variant_index(value: 0)
        case .original:
            try serializer.serialize_variant_index(value: 1)
        case .file:
            try serializer.serialize_variant_index(value: 2)
        case .diff:
            try serializer.serialize_variant_index(value: 3)
        case .operationJson:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> OpenTarget {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .record
        case 1:
            try deserializer.decrease_container_depth()
            return .original
        case 2:
            try deserializer.decrease_container_depth()
            return .file
        case 3:
            try deserializer.decrease_container_depth()
            return .diff
        case 4:
            try deserializer.decrease_container_depth()
            return .operationJson
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for OpenTarget: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> OpenTarget {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// An operation's stored records, field content and optional file comparison.
public struct OperationDetails: Hashable, Equatable {
    /// Requested full observation ID, including for missing records.
    public var operation: String
    /// Missing and conflicted identities stay explicit.
    public var status: RecordLookupStatus
    /// Accepted observation only; never populated for a conflict.
    public var observation: Observation?
    /// All retained original encodings, including quarantined variants.
    public var records: [RawRecord]
    /// Exact content and explicit field gaps.
    public var fields: [FieldContent]
    /// Present for file revisions; absent snapshots remain unavailable.
    public var comparison: Comparison?

    public init(operation: String, status: RecordLookupStatus, observation: Observation?, records: [RawRecord], fields: [FieldContent], comparison: Comparison?) {
        self.operation = operation
        self.status = status
        self.observation = observation
        self.records = records
        self.fields = fields
        self.comparison = comparison
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.operation)
        try self.status.serialize(serializer: serializer)
        try serializeOption(value: self.observation, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.records, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.fields, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.comparison, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> OperationDetails {
        try deserializer.increase_container_depth()
        let operation = try deserializer.deserialize_str()
        let status = try RecordLookupStatus.deserialize(deserializer: deserializer)
        let observation = try deserializeOption(deserializer: deserializer) { deserializer in
            try Observation.deserialize(deserializer: deserializer)
        }
        let records = try deserializeArray(deserializer: deserializer) { deserializer in
            try RawRecord.deserialize(deserializer: deserializer)
        }
        let fields = try deserializeArray(deserializer: deserializer) { deserializer in
            try FieldContent.deserialize(deserializer: deserializer)
        }
        let comparison = try deserializeOption(deserializer: deserializer) { deserializer in
            try Comparison.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return OperationDetails(operation: operation, status: status, observation: observation, records: records, fields: fields, comparison: comparison)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> OperationDetails {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Record/content request state with generated native payload codecs.
indirect public enum OperationDetailsState: Hashable, Equatable {
    /// No request has run.
    case idle
    /// Awaiting records and content from the host.
    case loading
    /// Stored records and content, including missing or quarantined records.
    case ready(OperationDetails)
    /// Presentable host error, available for retry.
    case failed(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> OperationDetailsState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            let x = try OperationDetails.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ready(x)
        case 3:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for OperationDetailsState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> OperationDetailsState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Cached record/content lookup for one operation, independently retryable.
public struct OperationDetailsView: Hashable, Equatable {
    /// Full requested observation ID.
    public var operation: String
    /// Loading status, error or the operation's records and content.
    public var state: OperationDetailsState

    public init(operation: String, state: OperationDetailsState) {
        self.operation = operation
        self.state = state
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.operation)
        try self.state.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> OperationDetailsView {
        try deserializer.increase_container_depth()
        let operation = try deserializer.deserialize_str()
        let state = try OperationDetailsState.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return OperationDetailsView(operation: operation, state: state)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> OperationDetailsView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Bounded scan parameters. Continuation order does not establish chronology.
public struct Page: Hashable, Equatable {
    /// Exclusive full observation ID; never a durable subscription cursor.
    public var after: String?
    /// Maximum candidates to inspect, between 1 and 1000.
    public var limit: UInt32

    public init(after: String?, limit: UInt32) {
        self.after = after
        self.limit = limit
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.after, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_u32(value: self.limit)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Page {
        try deserializer.increase_container_depth()
        let after = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let limit = try deserializer.deserialize_u32()
        try deserializer.decrease_container_depth()
        return Page(after: after, limit: limit)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Page {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Continuation and progress for a bounded engine scan.
public struct Paging: Hashable, Equatable {
    /// Request status, independent of cached rows.
    public var state: RequestState
    /// Exclusive observation-ID cursor, never a subscription cursor.
    public var nextAfter: String?
    /// Total candidates inspected by this scan.
    public var scanned: UInt64
    /// True only after a successful page has no continuation.
    public var exhausted: Bool

    public init(state: RequestState, nextAfter: String?, scanned: UInt64, exhausted: Bool) {
        self.state = state
        self.nextAfter = nextAfter
        self.scanned = scanned
        self.exhausted = exhausted
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.state.serialize(serializer: serializer)
        try serializeOption(value: self.nextAfter, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_u64(value: self.scanned)
        try serializer.serialize_bool(value: self.exhausted)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Paging {
        try deserializer.increase_container_depth()
        let state = try RequestState.deserialize(deserializer: deserializer)
        let nextAfter = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let scanned = try deserializer.deserialize_u64()
        let exhausted = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return Paging(state: state, nextAfter: nextAfter, scanned: scanned, exhausted: exhausted)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Paging {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A contributor may have several simultaneous connections on different hosts.
public struct PresenceEntry: Hashable, Equatable {
    /// Connection identity unique inside this workspace's peer activity snapshot.
    public var connectionId: String
    /// Actual contributor, never inferred from a host label.
    public var contributorId: String
    /// Reported connection state.
    public var status: PresenceStatus
    /// Repository being worked on, if reported.
    public var repositoryId: String?
    /// Branch name within the reported repository.
    public var branch: String?
    /// Repository-relative file path, if reported.
    public var file: String?
    /// Host in this workspace's authorized discovery bindings, if reported.
    public var hostId: String?
    /// Supplied work description, without inferred activity.
    public var summary: String?
    /// Producer observation time in Unix milliseconds, never a recovery cursor.
    public var observedAtMs: UInt64
    /// Exclusive freshness deadline in the same clock domain.
    public var validUntilMs: UInt64

    public init(connectionId: String, contributorId: String, status: PresenceStatus, repositoryId: String?, branch: String?, file: String?, hostId: String?, summary: String?, observedAtMs: UInt64, validUntilMs: UInt64) {
        self.connectionId = connectionId
        self.contributorId = contributorId
        self.status = status
        self.repositoryId = repositoryId
        self.branch = branch
        self.file = file
        self.hostId = hostId
        self.summary = summary
        self.observedAtMs = observedAtMs
        self.validUntilMs = validUntilMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.connectionId)
        try serializer.serialize_str(value: self.contributorId)
        try self.status.serialize(serializer: serializer)
        try serializeOption(value: self.repositoryId, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.branch, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.file, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.hostId, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.summary, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_u64(value: self.observedAtMs)
        try serializer.serialize_u64(value: self.validUntilMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> PresenceEntry {
        try deserializer.increase_container_depth()
        let connectionId = try deserializer.deserialize_str()
        let contributorId = try deserializer.deserialize_str()
        let status = try PresenceStatus.deserialize(deserializer: deserializer)
        let repositoryId = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let branch = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let file = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let hostId = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let summary = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let observedAtMs = try deserializer.deserialize_u64()
        let validUntilMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return PresenceEntry(connectionId: connectionId, contributorId: contributorId, status: status, repositoryId: repositoryId, branch: branch, file: file, hostId: hostId, summary: summary, observedAtMs: observedAtMs, validUntilMs: validUntilMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> PresenceEntry {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full peer activity replacement from the selected workspace's adapter.
public struct PresenceSnapshot: Hashable, Equatable {
    /// Workspace scope; must match the pending operation.
    public var workspaceId: String
    /// Adapter's current Unix time used to evaluate freshness.
    public var asOfMs: UInt64
    /// Complete currently visible connections, including explicit offline reports.
    public var entries: [PresenceEntry]

    public init(workspaceId: String, asOfMs: UInt64, entries: [PresenceEntry]) {
        self.workspaceId = workspaceId
        self.asOfMs = asOfMs
        self.entries = entries
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_u64(value: self.asOfMs)
        try serializeArray(value: self.entries, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> PresenceSnapshot {
        try deserializer.increase_container_depth()
        let workspaceId = try deserializer.deserialize_str()
        let asOfMs = try deserializer.deserialize_u64()
        let entries = try deserializeArray(deserializer: deserializer) { deserializer in
            try PresenceEntry.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return PresenceSnapshot(workspaceId: workspaceId, asOfMs: asOfMs, entries: entries)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> PresenceSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Member connection status, with unknown distinct from explicitly offline.
indirect public enum PresenceStatus: Hashable, Equatable {
    /// No unexpired observation is available.
    case unknown
    /// Contributor is actively connected.
    case online
    /// Contributor is connected but away.
    case away
    /// The adapter explicitly observed a disconnect.
    case offline

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unknown:
            try serializer.serialize_variant_index(value: 0)
        case .online:
            try serializer.serialize_variant_index(value: 1)
        case .away:
            try serializer.serialize_variant_index(value: 2)
        case .offline:
            try serializer.serialize_variant_index(value: 3)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> PresenceStatus {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unknown
        case 1:
            try deserializer.decrease_container_depth()
            return .online
        case 2:
            try deserializer.decrease_container_depth()
            return .away
        case 3:
            try deserializer.decrease_container_depth()
            return .offline
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for PresenceStatus: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> PresenceStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Scope completeness, independent of freshness or the number of returned rows.
indirect public enum ProjectionAvailability: Hashable, Equatable {
    /// Provider returned all results in the requested scope without known gaps.
    case complete
    /// Bounded results, unresolved records/content, or incomplete derivation.
    case partial
    /// The adapter or required controller mapping is unavailable.
    case unavailable

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .complete:
            try serializer.serialize_variant_index(value: 0)
        case .partial:
            try serializer.serialize_variant_index(value: 1)
        case .unavailable:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionAvailability {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .complete
        case 1:
            try deserializer.decrease_container_depth()
            return .partial
        case 2:
            try deserializer.decrease_container_depth()
            return .unavailable
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ProjectionAvailability: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionAvailability {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Projection intents. Only matching host continuations can replace input state.
indirect public enum ProjectionEvent: Hashable, Equatable {
    /// Bind the current authorized provider/audience and load all destinations.
    case connect(Context)
    /// Revalidate upstream sources and replace all destinations from the start.
    case refresh
    /// Change the bounded engine read budget (1 through 1000) and refresh.
    case setLimit(UInt32)
    /// Filter one destination using supplied fields only.
    case setFilter(kind: ProjectionKind, filter: ProjectionFilter)
    /// Select a stable row key, or clear selection.
    case select(ProjectionSelection?)
    /// Open a reference actually supplied on this row in shared history state.
    case inspect(selection: ProjectionSelection, reference: ProjectionReference)
    /// Retire pending reads after delivery continuity is lost.
    case suspend
    /// Resume with an atomic replacement; never resume by maximum operation ID.
    case reconnect
    /// Clear this client's projection state and retire all continuations.
    case disconnect
    /// Reconcile a background change, allowing hosts to reuse recently read sources.
    case changed

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .refresh:
            try serializer.serialize_variant_index(value: 1)
        case .setLimit(let x):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_u32(value: x)
        case .setFilter(let kind, let filter):
            try serializer.serialize_variant_index(value: 3)
            try kind.serialize(serializer: serializer)
            try filter.serialize(serializer: serializer)
        case .select(let x):
            try serializer.serialize_variant_index(value: 4)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try value.serialize(serializer: serializer)
            }
        case .inspect(let selection, let reference):
            try serializer.serialize_variant_index(value: 5)
            try selection.serialize(serializer: serializer)
            try reference.serialize(serializer: serializer)
        case .suspend:
            try serializer.serialize_variant_index(value: 6)
        case .reconnect:
            try serializer.serialize_variant_index(value: 7)
        case .disconnect:
            try serializer.serialize_variant_index(value: 8)
        case .changed:
            try serializer.serialize_variant_index(value: 9)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try Context.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .refresh
        case 2:
            let x = try deserializer.deserialize_u32()
            try deserializer.decrease_container_depth()
            return .setLimit(x)
        case 3:
            let kind = try ProjectionKind.deserialize(deserializer: deserializer)
            let filter = try ProjectionFilter.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .setFilter(kind: kind, filter: filter)
        case 4:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try ProjectionSelection.deserialize(deserializer: deserializer)
            }
            try deserializer.decrease_container_depth()
            return .select(x)
        case 5:
            let selection = try ProjectionSelection.deserialize(deserializer: deserializer)
            let reference = try ProjectionReference.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .inspect(selection: selection, reference: reference)
        case 6:
            try deserializer.decrease_container_depth()
            return .suspend
        case 7:
            try deserializer.decrease_container_depth()
            return .reconnect
        case 8:
            try deserializer.decrease_container_depth()
            return .disconnect
        case 9:
            try deserializer.decrease_container_depth()
            return .changed
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ProjectionEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Local conjunctive filters over supplied display fields.
public struct ProjectionFilter: Hashable, Equatable {
    /// Literal case-sensitive substring in the supplied title or summary.
    public var text: String
    /// Exact opaque provider status, when selected.
    public var status: String?
    /// Every requested label must be present on a row.
    public var labels: [String]

    public init(text: String, status: String?, labels: [String]) {
        self.text = text
        self.status = status
        self.labels = labels
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.text)
        try serializeOption(value: self.status, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeArray(value: self.labels, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionFilter {
        try deserializer.increase_container_depth()
        let text = try deserializer.deserialize_str()
        let status = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let labels = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return ProjectionFilter(text: text, status: status, labels: labels)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionFilter {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Freshness of one result and all of its rows, preserved across client filtering.
public struct ProjectionFreshness: Hashable, Equatable {
    /// Explicit provider assessment.
    public var status: FreshnessStatus
    /// When this result was computed, if supplied; not an ordering watermark.
    public var generatedAtMs: UInt64?
    /// Opaque provider checkpoint; clients never order it or use it as a page cursor.
    public var checkpoint: String?

    public init(status: FreshnessStatus, generatedAtMs: UInt64?, checkpoint: String?) {
        self.status = status
        self.generatedAtMs = generatedAtMs
        self.checkpoint = checkpoint
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.status.serialize(serializer: serializer)
        try serializeOption(value: self.generatedAtMs, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeOption(value: self.checkpoint, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionFreshness {
        try deserializer.increase_container_depth()
        let status = try FreshnessStatus.deserialize(deserializer: deserializer)
        let generatedAtMs = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let checkpoint = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return ProjectionFreshness(status: status, generatedAtMs: generatedAtMs, checkpoint: checkpoint)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionFreshness {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A presentable limitation with any exact address known to the provider.
public struct ProjectionGap: Hashable, Equatable {
    /// Missing, conflicted or otherwise unresolved history address, when known.
    public var reference: ProjectionReference?
    /// Provider-supplied explanation; never interpreted as a status code.
    public var message: String

    public init(reference: ProjectionReference?, message: String) {
        self.reference = reference
        self.message = message
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.reference, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_str(value: self.message)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionGap {
        try deserializer.increase_container_depth()
        let reference = try deserializeOption(deserializer: deserializer) { deserializer in
            try ProjectionReference.deserialize(deserializer: deserializer)
        }
        let message = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return ProjectionGap(reference: reference, message: message)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionGap {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One destination's input; completeness and freshness are always explicit.
public struct ProjectionInput: Hashable, Equatable {
    /// Destination view.
    public var kind: ProjectionKind
    /// Currentness applies to the entire supplied result.
    public var freshness: ProjectionFreshness
    /// Distinguishes known empty results from partial or unavailable results.
    public var availability: ProjectionAvailability
    /// Supplied scope total, possibly unknown for partial/unavailable results.
    public var total: UInt64?
    /// Rows in provider order; clients do not sort by observation identity.
    public var rows: [ProjectionRow]
    /// Explicit limitations, including bounds, conflicts and missing content.
    public var gaps: [ProjectionGap]

    public init(kind: ProjectionKind, freshness: ProjectionFreshness, availability: ProjectionAvailability, total: UInt64?, rows: [ProjectionRow], gaps: [ProjectionGap]) {
        self.kind = kind
        self.freshness = freshness
        self.availability = availability
        self.total = total
        self.rows = rows
        self.gaps = gaps
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try self.freshness.serialize(serializer: serializer)
        try self.availability.serialize(serializer: serializer)
        try serializeOption(value: self.total, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeArray(value: self.rows, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.gaps, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionInput {
        try deserializer.increase_container_depth()
        let kind = try ProjectionKind.deserialize(deserializer: deserializer)
        let freshness = try ProjectionFreshness.deserialize(deserializer: deserializer)
        let availability = try ProjectionAvailability.deserialize(deserializer: deserializer)
        let total = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let rows = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionRow.deserialize(deserializer: deserializer)
        }
        let gaps = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionGap.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ProjectionInput(kind: kind, freshness: freshness, availability: availability, total: total, rows: rows, gaps: gaps)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionInput {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Presentation destination, not a controller taxonomy or an engine record kind.
indirect public enum ProjectionKind: Hashable, Equatable {
    /// Recorded workspace activity.
    case activity
    /// Provider-supplied tasks.
    case task
    /// Provider-supplied errors.
    case error
    /// Items the provider has placed in triage.
    case triage
    /// Requests the provider has marked as needing human input.
    case needInput

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .activity:
            try serializer.serialize_variant_index(value: 0)
        case .task:
            try serializer.serialize_variant_index(value: 1)
        case .error:
            try serializer.serialize_variant_index(value: 2)
        case .triage:
            try serializer.serialize_variant_index(value: 3)
        case .needInput:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .activity
        case 1:
            try deserializer.decrease_container_depth()
            return .task
        case 2:
            try deserializer.decrease_container_depth()
            return .error
        case 3:
            try deserializer.decrease_container_depth()
            return .triage
        case 4:
            try deserializer.decrease_container_depth()
            return .needInput
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ProjectionKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Replacement-read lifecycle, independent of each result's completeness.
indirect public enum ProjectionLoadState: Hashable, Equatable {
    /// No context has been loaded.
    case idle
    /// An atomic replacement is pending; old rows may remain visible as stale.
    case loading
    /// Host supplied and validated all five inputs.
    case ready
    /// Transport continuity was lost; old rows remain stale until reconnect.
    case suspended
    /// Read failed; a refresh may retry.
    case failed(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .suspended:
            try serializer.serialize_variant_index(value: 3)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionLoadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            try deserializer.decrease_container_depth()
            return .suspended
        case 4:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ProjectionLoadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionLoadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Read all five destinations for one authorized audience and chain.
public struct ProjectionQuery: Hashable, Equatable {
    /// Explicit provider, workspace, authenticated contributor and logical chain.
    public var context: Context
    /// Maximum engine candidates to read, from 1 to 1000; not a result total.
    public var limit: UInt32
    /// Revalidate upstream sources instead of reusing a recent read.
    public var refreshSources: Bool

    public init(context: Context, limit: UInt32, refreshSources: Bool) {
        self.context = context
        self.limit = limit
        self.refreshSources = refreshSources
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try serializer.serialize_u32(value: self.limit)
        try serializer.serialize_bool(value: self.refreshSources)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionQuery {
        try deserializer.increase_container_depth()
        let context = try Context.deserialize(deserializer: deserializer)
        let limit = try deserializer.deserialize_u32()
        let refreshSources = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return ProjectionQuery(context: context, limit: limit, refreshSources: refreshSources)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionQuery {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full history address within the enclosing snapshot's logical chain.
///
/// At least one of observation/item is required. If both are present, the item
/// is the logical identity of that observation, not a note target or link endpoint.
/// Use separate references for targets, endpoints and summary coverage.
public struct ProjectionReference: Hashable, Equatable {
    /// Full 256-bit observation identity in lowercase hexadecimal, never a prefix.
    public var observation: String?
    /// Full 256-bit logical item identity, independent of the observation ID.
    public var item: String?
    /// Full digest of an exact stored representation, only with an observation.
    public var recordHash: String?

    public init(observation: String?, item: String?, recordHash: String?) {
        self.observation = observation
        self.item = item
        self.recordHash = recordHash
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.observation, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.item, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.recordHash, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionReference {
        try deserializer.increase_container_depth()
        let observation = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let item = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let recordHash = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return ProjectionReference(observation: observation, item: item, recordHash: recordHash)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionReference {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Generated-shell response with the binary layout of [`ProjectionOutput`].
indirect public enum ProjectionResponse: Hashable, Equatable {
    /// Complete atomic input envelope, with explicit partial/unavailable views.
    case ok(ProjectionSnapshot)
    /// Presentable host failure; retained rows are marked stale.
    case err(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ProjectionSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ProjectionResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One supplied presentation row. Status and labels have no app-core semantics.
public struct ProjectionRow: Hashable, Equatable {
    /// Stable provider key, unique within its destination; never a shortened ID.
    public var key: String
    /// Supplied heading.
    public var title: String
    /// Optional supplied display text; drill-down uses the retained references.
    public var summary: String?
    /// Optional public HTTPS source page, distinct from the exact history records.
    public var url: String?
    /// Opaque provider status; app-core only filters for exact equality.
    public var status: String?
    /// Opaque supplied labels; app-core never infers them from recorded text.
    public var labels: [String]
    /// Records that produced the row; each source must name an observation.
    /// Retain its logical item and original encoding digest whenever available.
    public var sources: [ProjectionReference]
    /// Targets, Link endpoints, summary coverage or other supplied history links.
    public var related: [ProjectionReference]

    public init(key: String, title: String, summary: String?, url: String?, status: String?, labels: [String], sources: [ProjectionReference], related: [ProjectionReference]) {
        self.key = key
        self.title = title
        self.summary = summary
        self.url = url
        self.status = status
        self.labels = labels
        self.sources = sources
        self.related = related
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.key)
        try serializer.serialize_str(value: self.title)
        try serializeOption(value: self.summary, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.url, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.status, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeArray(value: self.labels, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.sources, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.related, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionRow {
        try deserializer.increase_container_depth()
        let key = try deserializer.deserialize_str()
        let title = try deserializer.deserialize_str()
        let summary = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let url = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let status = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let labels = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let sources = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionReference.deserialize(deserializer: deserializer)
        }
        let related = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionReference.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ProjectionRow(key: key, title: title, summary: summary, url: url, status: status, labels: labels, sources: sources, related: related)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionRow {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Stable selection within one destination; source IDs remain on its row.
public struct ProjectionSelection: Hashable, Equatable {
    /// Selected destination.
    public var kind: ProjectionKind
    /// Provider-assigned row key, independent of physical observation updates.
    public var key: String

    public init(kind: ProjectionKind, key: String) {
        self.kind = kind
        self.key = key
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.key)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionSelection {
        try deserializer.increase_container_depth()
        let kind = try ProjectionKind.deserialize(deserializer: deserializer)
        let key = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return ProjectionSelection(kind: kind, key: key)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionSelection {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Versioned replacement input shared by Evo, standalone/managed hosts and clients.
public struct ProjectionSnapshot: Hashable, Equatable {
    /// Required shared input version, independent of controller payload versions.
    public var version: UInt16
    /// Authorized workspace scope; a chain alone does not establish visibility.
    public var workspaceId: String
    /// Exactly one logical chain; every history reference is relative to it.
    public var chain: String
    /// Exactly one input for each destination, including unavailable destinations.
    public var inputs: [ProjectionInput]

    public init(version: UInt16, workspaceId: String, chain: String, inputs: [ProjectionInput]) {
        self.version = version
        self.workspaceId = workspaceId
        self.chain = chain
        self.inputs = inputs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u16(value: self.version)
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.chain)
        try serializeArray(value: self.inputs, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionSnapshot {
        try deserializer.increase_container_depth()
        let version = try deserializer.deserialize_u16()
        let workspaceId = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        let inputs = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionInput.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ProjectionSnapshot(version: version, workspaceId: workspaceId, chain: chain, inputs: inputs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One filtered list/board, suitable for compact and wide presentations.
public struct ProjectionView: Hashable, Equatable {
    /// Presentation destination.
    public var kind: ProjectionKind
    /// Active client filter.
    public var filter: ProjectionFilter
    /// Rows in supplied order after filtering.
    public var rows: [ProjectionRow]
    /// Supplied scope total, not changed by local filtering.
    public var total: UInt64?
    /// Number of rows loaded before filtering, possibly below the scope total.
    public var loadedCount: UInt64
    /// Number of rows visible after local filtering.
    public var visibleCount: UInt64
    /// Completeness supplied by the provider.
    public var availability: ProjectionAvailability
    /// Provider details, marked stale after a local invalidation or failed refresh.
    public var freshness: ProjectionFreshness
    /// Supplied limitations and exact addresses where available.
    public var gaps: [ProjectionGap]

    public init(kind: ProjectionKind, filter: ProjectionFilter, rows: [ProjectionRow], total: UInt64?, loadedCount: UInt64, visibleCount: UInt64, availability: ProjectionAvailability, freshness: ProjectionFreshness, gaps: [ProjectionGap]) {
        self.kind = kind
        self.filter = filter
        self.rows = rows
        self.total = total
        self.loadedCount = loadedCount
        self.visibleCount = visibleCount
        self.availability = availability
        self.freshness = freshness
        self.gaps = gaps
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try self.filter.serialize(serializer: serializer)
        try serializeArray(value: self.rows, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.total, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializer.serialize_u64(value: self.loadedCount)
        try serializer.serialize_u64(value: self.visibleCount)
        try self.availability.serialize(serializer: serializer)
        try self.freshness.serialize(serializer: serializer)
        try serializeArray(value: self.gaps, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionView {
        try deserializer.increase_container_depth()
        let kind = try ProjectionKind.deserialize(deserializer: deserializer)
        let filter = try ProjectionFilter.deserialize(deserializer: deserializer)
        let rows = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionRow.deserialize(deserializer: deserializer)
        }
        let total = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let loadedCount = try deserializer.deserialize_u64()
        let visibleCount = try deserializer.deserialize_u64()
        let availability = try ProjectionAvailability.deserialize(deserializer: deserializer)
        let freshness = try ProjectionFreshness.deserialize(deserializer: deserializer)
        let gaps = try deserializeArray(deserializer: deserializer) { deserializer in
            try ProjectionGap.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ProjectionView(kind: kind, filter: filter, rows: rows, total: total, loadedCount: loadedCount, visibleCount: visibleCount, availability: availability, freshness: freshness, gaps: gaps)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Five independent destinations sharing one replacement and context lifetime.
public struct ProjectionViewModel: Hashable, Equatable {
    /// Current authorized provider, contributor, workspace and chain.
    public var context: Context?
    /// Host read state; unavailable destinations are reported individually.
    public var load: ProjectionLoadState
    /// Whether retained results require a replacement read.
    public var needsRefresh: Bool
    /// Stable selection, retained through filters and same-context refreshes.
    public var selected: ProjectionSelection?
    /// Recorded activity list.
    public var activity: ProjectionView
    /// Supplied task list or board.
    public var tasks: ProjectionView
    /// Supplied error list.
    public var errors: ProjectionView
    /// Supplied triage list.
    public var triage: ProjectionView
    /// Supplied requests for human input.
    public var needInput: ProjectionView
    /// Invalid client selection or drill-down, separate from read failures.
    public var actionError: EffectError?

    public init(context: Context?, load: ProjectionLoadState, needsRefresh: Bool, selected: ProjectionSelection?, activity: ProjectionView, tasks: ProjectionView, errors: ProjectionView, triage: ProjectionView, needInput: ProjectionView, actionError: EffectError?) {
        self.context = context
        self.load = load
        self.needsRefresh = needsRefresh
        self.selected = selected
        self.activity = activity
        self.tasks = tasks
        self.errors = errors
        self.triage = triage
        self.needInput = needInput
        self.actionError = actionError
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.context, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.load.serialize(serializer: serializer)
        try serializer.serialize_bool(value: self.needsRefresh)
        try serializeOption(value: self.selected, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.activity.serialize(serializer: serializer)
        try self.tasks.serialize(serializer: serializer)
        try self.errors.serialize(serializer: serializer)
        try self.triage.serialize(serializer: serializer)
        try self.needInput.serialize(serializer: serializer)
        try serializeOption(value: self.actionError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ProjectionViewModel {
        try deserializer.increase_container_depth()
        let context = try deserializeOption(deserializer: deserializer) { deserializer in
            try Context.deserialize(deserializer: deserializer)
        }
        let load = try ProjectionLoadState.deserialize(deserializer: deserializer)
        let needsRefresh = try deserializer.deserialize_bool()
        let selected = try deserializeOption(deserializer: deserializer) { deserializer in
            try ProjectionSelection.deserialize(deserializer: deserializer)
        }
        let activity = try ProjectionView.deserialize(deserializer: deserializer)
        let tasks = try ProjectionView.deserialize(deserializer: deserializer)
        let errors = try ProjectionView.deserialize(deserializer: deserializer)
        let triage = try ProjectionView.deserialize(deserializer: deserializer)
        let needInput = try ProjectionView.deserialize(deserializer: deserializer)
        let actionError = try deserializeOption(deserializer: deserializer) { deserializer in
            try EffectError.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ProjectionViewModel(context: context, load: load, needsRefresh: needsRefresh, selected: selected, activity: activity, tasks: tasks, errors: errors, triage: triage, needInput: needInput, actionError: actionError)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ProjectionViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host operation scoped only to a caller-resolved logical chain.
public struct Query: Hashable, Equatable {
    /// Opaque chain binding resolved by the host independently of workspace UI.
    public var chain: String
    /// Exact requested operation.
    public var action: QueryAction

    public init(chain: String, action: QueryAction) {
        self.chain = chain
        self.action = action
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.chain)
        try self.action.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Query {
        try deserializer.increase_container_depth()
        let chain = try deserializer.deserialize_str()
        let action = try QueryAction.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return Query(chain: chain, action: action)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Query {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Engine reads and platform actions required by the history reducer.
indirect public enum QueryAction: Hashable, Equatable {
    /// Scan accepted history with conjunctive semantic filters.
    case history(filter: Filter, page: Page)
    /// Search exact recorded bytes; gaps remain part of the result.
    case search(text: String, filter: Filter, page: Page)
    /// Load observations of a logical item through bounded pages.
    case item(item: String, page: Page)
    /// Fetch exact records and fields, including quarantined representations.
    case operationDetails(operation: String)
    /// Ask the platform to open recorded content through its capabilities.
    case `open`(record: RecordRef, target: OpenTarget)
    /// Atomically replace loaded windows after reconnect or a source change.
    case reconcile(Reconcile)
    /// Read a versioned, indexed Activity window or advance its construction.
    case timeline(TimelineRequest)
    /// Open an exact occurrence in its declared physical source.
    case openAt(address: TimelineTarget, target: OpenTarget)
    /// Read an immutable commit summary and patch from the host-bound repository.
    case commit(repository: String, oid: String)
    /// Resolve both immutable sides of an advertised Git file change.
    case commitFile(change: TimelineCommitFile)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .history(let filter, let page):
            try serializer.serialize_variant_index(value: 0)
            try filter.serialize(serializer: serializer)
            try page.serialize(serializer: serializer)
        case .search(let text, let filter, let page):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: text)
            try filter.serialize(serializer: serializer)
            try page.serialize(serializer: serializer)
        case .item(let item, let page):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: item)
            try page.serialize(serializer: serializer)
        case .operationDetails(let operation):
            try serializer.serialize_variant_index(value: 3)
            try serializer.serialize_str(value: operation)
        case .`open`(let record, let target):
            try serializer.serialize_variant_index(value: 4)
            try record.serialize(serializer: serializer)
            try target.serialize(serializer: serializer)
        case .reconcile(let x):
            try serializer.serialize_variant_index(value: 5)
            try x.serialize(serializer: serializer)
        case .timeline(let x):
            try serializer.serialize_variant_index(value: 6)
            try x.serialize(serializer: serializer)
        case .openAt(let address, let target):
            try serializer.serialize_variant_index(value: 7)
            try address.serialize(serializer: serializer)
            try target.serialize(serializer: serializer)
        case .commit(let repository, let oid):
            try serializer.serialize_variant_index(value: 8)
            try serializer.serialize_str(value: repository)
            try serializer.serialize_str(value: oid)
        case .commitFile(let change):
            try serializer.serialize_variant_index(value: 9)
            try change.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> QueryAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let filter = try Filter.deserialize(deserializer: deserializer)
            let page = try Page.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .history(filter: filter, page: page)
        case 1:
            let text = try deserializer.deserialize_str()
            let filter = try Filter.deserialize(deserializer: deserializer)
            let page = try Page.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .search(text: text, filter: filter, page: page)
        case 2:
            let item = try deserializer.deserialize_str()
            let page = try Page.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .item(item: item, page: page)
        case 3:
            let operation = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .operationDetails(operation: operation)
        case 4:
            let record = try RecordRef.deserialize(deserializer: deserializer)
            let target = try OpenTarget.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .`open`(record: record, target: target)
        case 5:
            let x = try Reconcile.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .reconcile(x)
        case 6:
            let x = try TimelineRequest.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .timeline(x)
        case 7:
            let address = try TimelineTarget.deserialize(deserializer: deserializer)
            let target = try OpenTarget.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .openAt(address: address, target: target)
        case 8:
            let repository = try deserializer.deserialize_str()
            let oid = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .commit(repository: repository, oid: oid)
        case 9:
            let change = try TimelineCommitFile.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .commitFile(change: change)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for QueryAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> QueryAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Named wire result matching the binary layout of [`QueryOutput`].
indirect public enum QueryResponse: Hashable, Equatable {
    /// Successful host result.
    case ok(QueryResult)
    /// Presentable host failure.
    case err(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> QueryResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try QueryResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for QueryResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> QueryResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Query response union checked against the pending operation by the reducer.
indirect public enum QueryResult: Hashable, Equatable {
    /// History or logical-item scan.
    case history(HistoryPage)
    /// Search scan including gaps.
    case search(SearchPage)
    /// Stored records and resolved content for one operation.
    case operationDetails(OperationDetails)
    /// Platform confirmed an open action.
    case opened
    /// Replacement loaded windows from one refreshed engine index.
    case reconciled(Reconciled)
    /// Indexed timeline response sharing one coherent snapshot.
    case timeline(TimelineResponse)
    /// Read-only commit document from the bound repository.
    case commit(repository: String, oid: String, content: String, metadata: String)
    /// Immutable UTF-8 file sides, or a binary descriptor with empty text sides.
    case commitFile(change: TimelineCommitFile, before: String, after: String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .history(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .search(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .operationDetails(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .opened:
            try serializer.serialize_variant_index(value: 3)
        case .reconciled(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .timeline(let x):
            try serializer.serialize_variant_index(value: 5)
            try x.serialize(serializer: serializer)
        case .commit(let repository, let oid, let content, let metadata):
            try serializer.serialize_variant_index(value: 6)
            try serializer.serialize_str(value: repository)
            try serializer.serialize_str(value: oid)
            try serializer.serialize_str(value: content)
            try serializer.serialize_str(value: metadata)
        case .commitFile(let change, let before, let after):
            try serializer.serialize_variant_index(value: 7)
            try change.serialize(serializer: serializer)
            try serializer.serialize_str(value: before)
            try serializer.serialize_str(value: after)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> QueryResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try HistoryPage.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .history(x)
        case 1:
            let x = try SearchPage.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .search(x)
        case 2:
            let x = try OperationDetails.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .operationDetails(x)
        case 3:
            try deserializer.decrease_container_depth()
            return .opened
        case 4:
            let x = try Reconciled.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .reconciled(x)
        case 5:
            let x = try TimelineResponse.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .timeline(x)
        case 6:
            let repository = try deserializer.deserialize_str()
            let oid = try deserializer.deserialize_str()
            let content = try deserializer.deserialize_str()
            let metadata = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .commit(repository: repository, oid: oid, content: content, metadata: metadata)
        case 7:
            let change = try TimelineCommitFile.deserialize(deserializer: deserializer)
            let before = try deserializer.deserialize_str()
            let after = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .commitFile(change: change, before: before, after: after)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for QueryResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> QueryResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exact archive bytes; conflicted variants are kept separately.
public struct RawRecord: Hashable, Equatable {
    /// Identity of this particular encoding.
    public var record: RecordRef
    /// Original stored encoding, never reserialized.
    public var bytes: [UInt8]

    public init(record: RecordRef, bytes: [UInt8]) {
        self.record = record
        self.bytes = bytes
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.record.serialize(serializer: serializer)
        try serializeArray(value: self.bytes, serializer: serializer) { item, serializer in
            try serializer.serialize_u8(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RawRecord {
        try deserializer.increase_container_depth()
        let record = try RecordRef.deserialize(deserializer: deserializer)
        let bytes = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u8()
        }
        try deserializer.decrease_container_depth()
        return RawRecord(record: record, bytes: bytes)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RawRecord {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Scope, bounds and currentness of a single source read.
public struct ReadReport: Hashable, Equatable {
    /// Stable source category such as `git.authors` or `github.issues`.
    public var topic: String
    /// Completeness within the declared scope.
    public var state: ReadState
    /// Human-readable scope, bound or failure reason.
    public var message: String
    /// Epoch milliseconds when this read was attempted; not a durable cursor.
    public var checkedAtMs: UInt64
    /// Earliest retry supplied by the service, if known.
    public var retryAtMs: UInt64?
    /// Public HTTPS source location without credentials.
    public var sourceUrl: String?

    public init(topic: String, state: ReadState, message: String, checkedAtMs: UInt64, retryAtMs: UInt64?, sourceUrl: String?) {
        self.topic = topic
        self.state = state
        self.message = message
        self.checkedAtMs = checkedAtMs
        self.retryAtMs = retryAtMs
        self.sourceUrl = sourceUrl
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.topic)
        try self.state.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.message)
        try serializer.serialize_u64(value: self.checkedAtMs)
        try serializeOption(value: self.retryAtMs, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeOption(value: self.sourceUrl, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ReadReport {
        try deserializer.increase_container_depth()
        let topic = try deserializer.deserialize_str()
        let state = try ReadState.deserialize(deserializer: deserializer)
        let message = try deserializer.deserialize_str()
        let checkedAtMs = try deserializer.deserialize_u64()
        let retryAtMs = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let sourceUrl = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return ReadReport(topic: topic, state: state, message: message, checkedAtMs: checkedAtMs, retryAtMs: retryAtMs, sourceUrl: sourceUrl)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ReadReport {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Whether the named read covers its declared scope.
indirect public enum ReadState: Hashable, Equatable {
    /// All results within the stated query scope were read.
    case complete
    /// The read reached a limit or one part failed.
    case partial
    /// No usable result is available.
    case unavailable
    /// This repository has no applicable source for the read.
    case notApplicable

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .complete:
            try serializer.serialize_variant_index(value: 0)
        case .partial:
            try serializer.serialize_variant_index(value: 1)
        case .unavailable:
            try serializer.serialize_variant_index(value: 2)
        case .notApplicable:
            try serializer.serialize_variant_index(value: 3)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ReadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .complete
        case 1:
            try deserializer.decrease_container_depth()
            return .partial
        case 2:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 3:
            try deserializer.decrease_container_depth()
            return .notApplicable
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ReadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ReadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One reconciliation read, evaluated against one refreshed engine index.
/// Page positions are transient scans, never reconnect checkpoints.
public struct Reconcile: Hashable, Equatable {
    /// Current history/search filter.
    public var filter: Filter
    /// Current literal search, if any.
    public var text: String
    /// Loaded history depth in bounded pages.
    public var historyPages: UInt32
    /// Loaded search depth in bounded pages; zero when search is closed.
    public var searchPages: UInt32
    /// Selected and expanded logical items, including their loaded depth.
    public var items: [ItemScan]
    /// Cached operation identities whose removal or quarantine must be checked.
    public var known: [String]
    /// Operations with open/cached details, whose late content must be re-read.
    public var details: [String]

    public init(filter: Filter, text: String, historyPages: UInt32, searchPages: UInt32, items: [ItemScan], known: [String], details: [String]) {
        self.filter = filter
        self.text = text
        self.historyPages = historyPages
        self.searchPages = searchPages
        self.items = items
        self.known = known
        self.details = details
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.filter.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.text)
        try serializer.serialize_u32(value: self.historyPages)
        try serializer.serialize_u32(value: self.searchPages)
        try serializeArray(value: self.items, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.known, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.details, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Reconcile {
        try deserializer.increase_container_depth()
        let filter = try Filter.deserialize(deserializer: deserializer)
        let text = try deserializer.deserialize_str()
        let historyPages = try deserializer.deserialize_u32()
        let searchPages = try deserializer.deserialize_u32()
        let items = try deserializeArray(deserializer: deserializer) { deserializer in
            try ItemScan.deserialize(deserializer: deserializer)
        }
        let known = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let details = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return Reconcile(filter: filter, text: text, historyPages: historyPages, searchPages: searchPages, items: items, known: known, details: details)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Reconcile {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Materialized replacement returned by one host read. No durable cursor is implied.
public struct Reconciled: Hashable, Equatable {
    /// Replacement loaded history window, beginning at the start of the chain.
    public var history: [HistoryPage]
    /// Replacement search matches and content gaps.
    public var search: [SearchPage]
    /// Replacement windows for the requested logical items.
    public var items: [ItemSnapshot]
    /// Every requested detail plus any missing/quarantined known operation.
    public var details: [OperationDetails]

    public init(history: [HistoryPage], search: [SearchPage], items: [ItemSnapshot], details: [OperationDetails]) {
        self.history = history
        self.search = search
        self.items = items
        self.details = details
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeArray(value: self.history, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.search, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.items, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.details, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Reconciled {
        try deserializer.increase_container_depth()
        let history = try deserializeArray(deserializer: deserializer) { deserializer in
            try HistoryPage.deserialize(deserializer: deserializer)
        }
        let search = try deserializeArray(deserializer: deserializer) { deserializer in
            try SearchPage.deserialize(deserializer: deserializer)
        }
        let items = try deserializeArray(deserializer: deserializer) { deserializer in
            try ItemSnapshot.deserialize(deserializer: deserializer)
        }
        let details = try deserializeArray(deserializer: deserializer) { deserializer in
            try OperationDetails.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return Reconciled(history: history, search: search, items: items, details: details)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Reconciled {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Lookup status independently of field-content availability.
indirect public enum RecordLookupStatus: Hashable, Equatable {
    /// One accepted representation.
    case found
    /// No accepted or retained representation is available.
    case missing
    /// Quarantined identity; no variant is selected as fact.
    case conflicted

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .found:
            try serializer.serialize_variant_index(value: 0)
        case .missing:
            try serializer.serialize_variant_index(value: 1)
        case .conflicted:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RecordLookupStatus {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .found
        case 1:
            try deserializer.decrease_container_depth()
            return .missing
        case 2:
            try deserializer.decrease_container_depth()
            return .conflicted
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RecordLookupStatus: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RecordLookupStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full observation identity plus digest of one exact retained representation.
public struct RecordRef: Hashable, Equatable {
    /// Full 256-bit observation ID in canonical lowercase hexadecimal.
    public var operation: String
    /// Full BLAKE3 digest of original encoded bytes, in lowercase hexadecimal.
    public var hash: String

    public init(operation: String, hash: String) {
        self.operation = operation
        self.hash = hash
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.operation)
        try serializer.serialize_str(value: self.hash)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RecordRef {
        try deserializer.increase_container_depth()
        let operation = try deserializer.deserialize_str()
        let hash = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return RecordRef(operation: operation, hash: hash)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RecordRef {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A recorded session item, without inferring current execution or ordering.
public struct RecordedSession: Hashable, Equatable {
    /// Full logical session identity used by the history filter.
    public var id: String
    /// Distinct recorded labels; conflicting or changing titles remain visible.
    public var labels: [String]
    /// Recorded lifecycle observations, never a claim that a runtime is alive.
    public var actions: [String]
    /// Original provider names, or the direct recorder identity.
    public var sources: [String]
    /// Exact accepted session observations within this bounded read.
    public var records: [SourceRecord]

    public init(id: String, labels: [String], actions: [String], sources: [String], records: [SourceRecord]) {
        self.id = id
        self.labels = labels
        self.actions = actions
        self.sources = sources
        self.records = records
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializeArray(value: self.labels, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.actions, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.sources, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.records, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RecordedSession {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let labels = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let actions = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let sources = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let records = try deserializeArray(deserializer: deserializer) { deserializer in
            try SourceRecord.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return RecordedSession(id: id, labels: labels, actions: actions, sources: sources, records: records)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RecordedSession {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Read intents; account interaction occurs only after the explicit user action.
indirect public enum RepositoryAction: Hashable, Equatable {
    /// Refresh Git, accessible GitHub data and recorded session items.
    case read
    /// Refresh local records while allowing a recent GitHub read to be reused.
    case poll
    /// Ask the host to connect a GitHub repository account, then read again.
    case signIn
    /// Remember this view's selected recorded session under its host binding.
    case remember(String?)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .read:
            try serializer.serialize_variant_index(value: 0)
        case .poll:
            try serializer.serialize_variant_index(value: 1)
        case .signIn:
            try serializer.serialize_variant_index(value: 2)
        case .remember(let x):
            try serializer.serialize_variant_index(value: 3)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .read
        case 1:
            try deserializer.decrease_container_depth()
            return .poll
        case 2:
            try deserializer.decrease_container_depth()
            return .signIn
        case 3:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .remember(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RepositoryAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Explicit repository-to-chain resolution in one workspace, never a global map.
public struct RepositoryChainBinding: Hashable, Equatable {
    /// Workspace through which the repository is selected.
    public var workspaceId: String
    /// Reusable repository identity.
    public var repositoryId: String
    /// That workspace's immutable logical chain reference.
    public var chain: String

    public init(workspaceId: String, repositoryId: String, chain: String) {
        self.workspaceId = workspaceId
        self.repositoryId = repositoryId
        self.chain = chain
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.repositoryId)
        try serializer.serialize_str(value: self.chain)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryChainBinding {
        try deserializer.increase_container_depth()
        let workspaceId = try deserializer.deserialize_str()
        let repositoryId = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return RepositoryChainBinding(workspaceId: workspaceId, repositoryId: repositoryId, chain: chain)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryChainBinding {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authorized subscription plus its exact selected repository.
public struct RepositoryContext: Hashable, Equatable {
    /// Provider, audience, workspace and chain.
    public var connection: Context
    /// Exact repository identity installed by the host.
    public var repositoryId: String

    public init(connection: Context, repositoryId: String) {
        self.connection = connection
        self.repositoryId = repositoryId
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.connection.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.repositoryId)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryContext {
        try deserializer.increase_container_depth()
        let connection = try Context.deserialize(deserializer: deserializer)
        let repositoryId = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return RepositoryContext(connection: connection, repositoryId: repositoryId)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryContext {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Repository read, account connection and recorded-session selection intents.
indirect public enum RepositoryEvent: Hashable, Equatable {
    /// Bind the authorized repository and read one replacement.
    case connect(RepositoryContext)
    /// Read all sources again, coalescing changes during a pending read.
    case refresh
    /// Local history changed; reuse recently checked GitHub data when possible.
    case changed
    /// Explicitly connect a GitHub account through the host.
    case signIn
    /// Select a recorded session's exact history, or clear the session filter.
    case selectSession(String?)
    /// Inspect an exact record actually supplied for this session.
    case inspect(session: String, record: SourceRecord)
    /// Retire pending reads after delivery continuity is lost.
    case suspend
    /// Resume by replacing all repository data.
    case reconnect
    /// Clear data and retire every previous continuation.
    case disconnect

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .refresh:
            try serializer.serialize_variant_index(value: 1)
        case .changed:
            try serializer.serialize_variant_index(value: 2)
        case .signIn:
            try serializer.serialize_variant_index(value: 3)
        case .selectSession(let x):
            try serializer.serialize_variant_index(value: 4)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .inspect(let session, let record):
            try serializer.serialize_variant_index(value: 5)
            try serializer.serialize_str(value: session)
            try record.serialize(serializer: serializer)
        case .suspend:
            try serializer.serialize_variant_index(value: 6)
        case .reconnect:
            try serializer.serialize_variant_index(value: 7)
        case .disconnect:
            try serializer.serialize_variant_index(value: 8)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try RepositoryContext.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .refresh
        case 2:
            try deserializer.decrease_container_depth()
            return .changed
        case 3:
            try deserializer.decrease_container_depth()
            return .signIn
        case 4:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .selectSession(x)
        case 5:
            let session = try deserializer.deserialize_str()
            let record = try SourceRecord.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .inspect(session: session, record: record)
        case 6:
            try deserializer.decrease_container_depth()
            return .suspend
        case 7:
            try deserializer.decrease_container_depth()
            return .reconnect
        case 8:
            try deserializer.decrease_container_depth()
            return .disconnect
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RepositoryEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Repository identity and display metadata, reusable across workspace attachments.
public struct RepositoryInfo: Hashable, Equatable {
    /// Stable repository identity, never a checkout path.
    public var id: String
    /// Display name.
    public var name: String
    /// Credential-free canonical Git locator, when published.
    public var remote: String?

    public init(id: String, name: String, remote: String?) {
        self.id = id
        self.name = name
        self.remote = remote
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.name)
        try serializeOption(value: self.remote, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryInfo {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let name = try deserializer.deserialize_str()
        let remote = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return RepositoryInfo(id: id, name: name, remote: remote)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Repository read lifetime, independent of the source's declared completeness.
indirect public enum RepositoryLoadState: Hashable, Equatable {
    /// No repository has been read.
    case idle
    /// A replacement is pending; previous results are stale.
    case loading
    /// The last replacement was admitted.
    case ready
    /// Delivery continuity was lost; retained data is stale.
    case suspended
    /// The read failed; retained data is stale.
    case failed(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .suspended:
            try serializer.serialize_variant_index(value: 3)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryLoadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            try deserializer.decrease_container_depth()
            return .suspended
        case 4:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RepositoryLoadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryLoadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One correlated replacement request for the current repository context.
public struct RepositoryQuery: Hashable, Equatable {
    /// Exact authorized selection; hosts resolve paths independently.
    public var context: RepositoryContext
    /// Requested read or explicit account connection.
    public var action: RepositoryAction

    public init(context: RepositoryContext, action: RepositoryAction) {
        self.context = context
        self.action = action
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.action.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryQuery {
        try deserializer.increase_container_depth()
        let context = try RepositoryContext.deserialize(deserializer: deserializer)
        let action = try RepositoryAction.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return RepositoryQuery(context: context, action: action)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryQuery {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Generated-shell result with the layout of [`RepositoryOutput`].
indirect public enum RepositoryResponse: Hashable, Equatable {
    /// Replacement repository data with per-source read reports.
    case ok(RepositoryResult)
    /// Presentable host failure.
    case err(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try RepositoryResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RepositoryResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Repository data and host-local selection acknowledgements remain distinct.
indirect public enum RepositoryResult: Hashable, Equatable {
    /// Replacement data with this view's host-retained recorded-session selection.
    case snapshot(snapshot: RepositorySnapshot, selectedSession: String?)
    /// The host persisted this view's latest selection preference.
    case remembered

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .snapshot(let snapshot, let selectedSession):
            try serializer.serialize_variant_index(value: 0)
            try snapshot.serialize(serializer: serializer)
            try serializeOption(value: selectedSession, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .remembered:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let snapshot = try RepositorySnapshot.deserialize(deserializer: deserializer)
            let selectedSession = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .snapshot(snapshot: snapshot, selectedSession: selectedSession)
        case 1:
            try deserializer.decrease_container_depth()
            return .remembered
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RepositoryResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One explicit host-installed repository and logical chain.
public struct RepositoryScope: Hashable, Equatable {
    /// Workspace visibility boundary.
    public var workspaceId: String
    /// Host-installed repository identity, including checkout isolation.
    public var repositoryId: String
    /// Logical history chain.
    public var chain: String

    public init(workspaceId: String, repositoryId: String, chain: String) {
        self.workspaceId = workspaceId
        self.repositoryId = repositoryId
        self.chain = chain
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.repositoryId)
        try serializer.serialize_str(value: self.chain)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryScope {
        try deserializer.increase_container_depth()
        let workspaceId = try deserializer.deserialize_str()
        let repositoryId = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return RepositoryScope(workspaceId: workspaceId, repositoryId: repositoryId, chain: chain)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryScope {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Atomic repository replacement scoped to one host-installed binding.
public struct RepositorySnapshot: Hashable, Equatable {
    /// Exact scope requested by the client and installed by the host.
    public var scope: RepositoryScope
    /// Epoch milliseconds of this snapshot attempt.
    public var checkedAtMs: UInt64
    /// Read-only local checkout details, if available.
    public var checkout: GitCheckout?
    /// GitHub metadata, if the remote and current credentials support it.
    public var github: GithubRepository?
    /// Account used for this read; absent for public unauthenticated access.
    public var account: String?
    /// Git authors within the read's declared bounds.
    public var gitAuthors: [GitAuthor]
    /// GitHub contribution history, distinct from collaboration access.
    public var contributors: [GithubPerson]
    /// Accessible GitHub collaborator entries, without Idle grants.
    public var collaborators: [GithubPerson]
    /// Local and imported recorded session items.
    public var sessions: [RecordedSession]
    /// Source availability and explicit bounds, including known empty results.
    public var reports: [ReadReport]

    public init(scope: RepositoryScope, checkedAtMs: UInt64, checkout: GitCheckout?, github: GithubRepository?, account: String?, gitAuthors: [GitAuthor], contributors: [GithubPerson], collaborators: [GithubPerson], sessions: [RecordedSession], reports: [ReadReport]) {
        self.scope = scope
        self.checkedAtMs = checkedAtMs
        self.checkout = checkout
        self.github = github
        self.account = account
        self.gitAuthors = gitAuthors
        self.contributors = contributors
        self.collaborators = collaborators
        self.sessions = sessions
        self.reports = reports
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.scope.serialize(serializer: serializer)
        try serializer.serialize_u64(value: self.checkedAtMs)
        try serializeOption(value: self.checkout, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.github, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.account, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeArray(value: self.gitAuthors, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.contributors, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.collaborators, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.sessions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.reports, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositorySnapshot {
        try deserializer.increase_container_depth()
        let scope = try RepositoryScope.deserialize(deserializer: deserializer)
        let checkedAtMs = try deserializer.deserialize_u64()
        let checkout = try deserializeOption(deserializer: deserializer) { deserializer in
            try GitCheckout.deserialize(deserializer: deserializer)
        }
        let github = try deserializeOption(deserializer: deserializer) { deserializer in
            try GithubRepository.deserialize(deserializer: deserializer)
        }
        let account = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let gitAuthors = try deserializeArray(deserializer: deserializer) { deserializer in
            try GitAuthor.deserialize(deserializer: deserializer)
        }
        let contributors = try deserializeArray(deserializer: deserializer) { deserializer in
            try GithubPerson.deserialize(deserializer: deserializer)
        }
        let collaborators = try deserializeArray(deserializer: deserializer) { deserializer in
            try GithubPerson.deserialize(deserializer: deserializer)
        }
        let sessions = try deserializeArray(deserializer: deserializer) { deserializer in
            try RecordedSession.deserialize(deserializer: deserializer)
        }
        let reports = try deserializeArray(deserializer: deserializer) { deserializer in
            try ReadReport.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return RepositorySnapshot(scope: scope, checkedAtMs: checkedAtMs, checkout: checkout, github: github, account: account, gitAuthors: gitAuthors, contributors: contributors, collaborators: collaborators, sessions: sessions, reports: reports)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositorySnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared repository and recorded-session presentation state.
public struct RepositoryViewModel: Hashable, Equatable {
    /// Current exact repository selection.
    public var context: RepositoryContext?
    /// Last admitted replacement; cleared on provider, audience or binding changes.
    public var snapshot: RepositorySnapshot?
    /// Full logical recorded-session identity, retained across refresh.
    public var selectedSession: String?
    /// Correlated request state.
    public var load: RepositoryLoadState
    /// Retained data requires a fresh replacement.
    public var needsRefresh: Bool
    /// Invalid user action, distinct from source read failures.
    public var actionError: EffectError?

    public init(context: RepositoryContext?, snapshot: RepositorySnapshot?, selectedSession: String?, load: RepositoryLoadState, needsRefresh: Bool, actionError: EffectError?) {
        self.context = context
        self.snapshot = snapshot
        self.selectedSession = selectedSession
        self.load = load
        self.needsRefresh = needsRefresh
        self.actionError = actionError
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.context, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.snapshot, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.selectedSession, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.load.serialize(serializer: serializer)
        try serializer.serialize_bool(value: self.needsRefresh)
        try serializeOption(value: self.actionError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RepositoryViewModel {
        try deserializer.increase_container_depth()
        let context = try deserializeOption(deserializer: deserializer) { deserializer in
            try RepositoryContext.deserialize(deserializer: deserializer)
        }
        let snapshot = try deserializeOption(deserializer: deserializer) { deserializer in
            try RepositorySnapshot.deserialize(deserializer: deserializer)
        }
        let selectedSession = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let load = try RepositoryLoadState.deserialize(deserializer: deserializer)
        let needsRefresh = try deserializer.deserialize_bool()
        let actionError = try deserializeOption(deserializer: deserializer) { deserializer in
            try EffectError.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return RepositoryViewModel(context: context, snapshot: snapshot, selectedSession: selectedSession, load: load, needsRefresh: needsRefresh, actionError: actionError)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RepositoryViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Request state preserves already loaded data during paging and retry.
indirect public enum RequestState: Hashable, Equatable {
    /// No request has run.
    case idle
    /// Awaiting the host.
    case loading
    /// The last request completed.
    case ready
    /// The last request failed; cached data remains available.
    case failed(EffectError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> RequestState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            let x = try EffectError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for RequestState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> RequestState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Reported execution stage. Only authenticated runtime facts can report success.
indirect public enum ResourceActionStage: Hashable, Equatable {
    /// Durable routing receipt only; neither runtime acceptance nor completion.
    case received
    /// Runtime-confirmed work in progress, with a safe progress message.
    case running(String)
    /// Runtime confirmed completion; discovery is refreshed separately.
    case succeeded
    /// Runtime confirmed a terminal failure.
    case failed(ResourceError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .received:
            try serializer.serialize_variant_index(value: 0)
        case .running(let x):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: x)
        case .succeeded:
            try serializer.serialize_variant_index(value: 2)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceActionStage {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .received
        case 1:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .running(x)
        case 2:
            try deserializer.decrease_container_depth()
            return .succeeded
        case 3:
            let x = try ResourceError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceActionStage: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceActionStage {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Reachability is independent of authorization.
indirect public enum ResourceAvailability: Hashable, Equatable {
    /// No current observation, including expired health records.
    case unknown
    /// Currently reported healthy.
    case available
    /// Reported unreachable; the resource identity remains intact.
    case unavailable

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unknown:
            try serializer.serialize_variant_index(value: 0)
        case .available:
            try serializer.serialize_variant_index(value: 1)
        case .unavailable:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceAvailability {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unknown
        case 1:
            try deserializer.decrease_container_depth()
            return .available
        case 2:
            try deserializer.decrease_container_depth()
            return .unavailable
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceAvailability: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceAvailability {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Actual runtime adapters connected by the host. All default to unavailable.
public struct ResourceCapabilities: Hashable, Equatable {
    /// Authorized compute connection adapter.
    public var connectHost: ResourceCapability
    /// Runtime-confirmed model selection adapter.
    public var selectModel: ResourceCapability
    /// Local model installation and serving adapter.
    public var installModel: ResourceCapability

    public init(connectHost: ResourceCapability, selectModel: ResourceCapability, installModel: ResourceCapability) {
        self.connectHost = connectHost
        self.selectModel = selectModel
        self.installModel = installModel
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.connectHost.serialize(serializer: serializer)
        try self.selectModel.serialize(serializer: serializer)
        try self.installModel.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceCapabilities {
        try deserializer.increase_container_depth()
        let connectHost = try ResourceCapability.deserialize(deserializer: deserializer)
        let selectModel = try ResourceCapability.deserialize(deserializer: deserializer)
        let installModel = try ResourceCapability.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ResourceCapabilities(connectHost: connectHost, selectModel: selectModel, installModel: installModel)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceCapabilities {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Connected adapter support, never inferred from directory registration.
indirect public enum ResourceCapability: Hashable, Equatable {
    /// No adapter can currently attempt this action.
    case unavailable
    /// An adapter can attempt it, subject to current authorization.
    case available

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unavailable:
            try serializer.serialize_variant_index(value: 0)
        case .available:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceCapability {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 1:
            try deserializer.decrease_container_depth()
            return .available
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceCapability: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceCapability {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider connection and authenticated audience for one workspace/chain binding.
public struct ResourceContext: Hashable, Equatable {
    /// Configured coordination adapter, without credentials.
    public var provider: String
    /// Workspace containing these resource bindings.
    public var workspaceId: String
    /// Authenticated audience; changing it retires all previous responses.
    public var contributorId: String
    /// Explicit workspace logical chain.
    public var chain: String
    /// Standalone or managed coordination route.
    public var mode: WorkspaceMode

    public init(provider: String, workspaceId: String, contributorId: String, chain: String, mode: WorkspaceMode) {
        self.provider = provider
        self.workspaceId = workspaceId
        self.contributorId = contributorId
        self.chain = chain
        self.mode = mode
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.provider)
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.chain)
        try self.mode.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceContext {
        try deserializer.increase_container_depth()
        let provider = try deserializer.deserialize_str()
        let workspaceId = try deserializer.deserialize_str()
        let contributorId = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        let mode = try WorkspaceMode.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ResourceContext(provider: provider, workspaceId: workspaceId, contributorId: contributorId, chain: chain, mode: mode)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceContext {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Safe operation error without credentials or provider diagnostics.
public struct ResourceError: Hashable, Equatable {
    /// Stable classification.
    public var code: ResourceErrorCode
    /// User-presentable explanation.
    public var message: String
    /// Explicit recovery guidance from the responsible adapter.
    public var retry: ResourceRetryAdvice

    public init(code: ResourceErrorCode, message: String, retry: ResourceRetryAdvice) {
        self.code = code
        self.message = message
        self.retry = retry
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.code.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.message)
        try self.retry.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceError {
        try deserializer.increase_container_depth()
        let code = try ResourceErrorCode.deserialize(deserializer: deserializer)
        let message = try deserializer.deserialize_str()
        let retry = try ResourceRetryAdvice.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ResourceError(code: code, message: message, retry: retry)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceError {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Safe resource failure classifications.
indirect public enum ResourceErrorCode: Hashable, Equatable {
    /// Malformed or mismatched host result.
    case invalidData
    /// Client intent is absent from current discovery or permitted actions.
    case invalidSelection
    /// Current authorization does not permit the operation.
    case forbidden
    /// Authentication is missing or no longer valid.
    case unauthenticated
    /// Runtime/provider cannot currently respond.
    case unavailable
    /// Adapter does not support the operation or protocol.
    case unsupported
    /// Revision, ownership, retry identity or current state conflicts.
    case conflict
    /// First-receipt deadline or retained retry result expired.
    case expired

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .invalidData:
            try serializer.serialize_variant_index(value: 0)
        case .invalidSelection:
            try serializer.serialize_variant_index(value: 1)
        case .forbidden:
            try serializer.serialize_variant_index(value: 2)
        case .unauthenticated:
            try serializer.serialize_variant_index(value: 3)
        case .unavailable:
            try serializer.serialize_variant_index(value: 4)
        case .unsupported:
            try serializer.serialize_variant_index(value: 5)
        case .conflict:
            try serializer.serialize_variant_index(value: 6)
        case .expired:
            try serializer.serialize_variant_index(value: 7)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceErrorCode {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .invalidData
        case 1:
            try deserializer.decrease_container_depth()
            return .invalidSelection
        case 2:
            try deserializer.decrease_container_depth()
            return .forbidden
        case 3:
            try deserializer.decrease_container_depth()
            return .unauthenticated
        case 4:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 5:
            try deserializer.decrease_container_depth()
            return .unsupported
        case 6:
            try deserializer.decrease_container_depth()
            return .conflict
        case 7:
            try deserializer.decrease_container_depth()
            return .expired
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceErrorCode: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceErrorCode {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client resource intents. Effect results cannot be forged by serialized events.
indirect public enum ResourceEvent: Hashable, Equatable {
    /// Bind an authenticated workspace and load its resources.
    case connect(ResourceContext)
    /// Refresh discovery and reconcile outstanding actions by original identity.
    case refresh
    /// Select a visible host for navigation, without connecting to it.
    case selectHost(String?)
    /// Select a visible provider for navigation, without adopting a model.
    case selectProvider(String?)
    /// Attempt one currently allowed runtime operation.
    case execute(request: ResourceRequest, mutation: ResourceMutation)
    /// Retry only after explicit adapter advice, retaining original payload/identity.
    case retry(String)
    /// Reconcile the original request without executing it again.
    case checkStatus(String)
    /// Update the provider-aligned Unix clock; backward ticks are ignored.
    case advanceClock(UInt64)
    /// Retire continuations after losing delivery continuity.
    case suspend
    /// Refresh the same context before recovering pending operations.
    case reconnect
    /// Retire all work and clear this client's resource scope.
    case disconnect
    /// Restore a host-persisted action as uncertain and query its original status.
    /// An elapsed first-receipt deadline does not prevent restoration or lookup.
    case restore(context: ResourceContext, request: ResourceRequest, mutation: ResourceMutation)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .refresh:
            try serializer.serialize_variant_index(value: 1)
        case .selectHost(let x):
            try serializer.serialize_variant_index(value: 2)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .selectProvider(let x):
            try serializer.serialize_variant_index(value: 3)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .execute(let request, let mutation):
            try serializer.serialize_variant_index(value: 4)
            try request.serialize(serializer: serializer)
            try mutation.serialize(serializer: serializer)
        case .retry(let x):
            try serializer.serialize_variant_index(value: 5)
            try serializer.serialize_str(value: x)
        case .checkStatus(let x):
            try serializer.serialize_variant_index(value: 6)
            try serializer.serialize_str(value: x)
        case .advanceClock(let x):
            try serializer.serialize_variant_index(value: 7)
            try serializer.serialize_u64(value: x)
        case .suspend:
            try serializer.serialize_variant_index(value: 8)
        case .reconnect:
            try serializer.serialize_variant_index(value: 9)
        case .disconnect:
            try serializer.serialize_variant_index(value: 10)
        case .restore(let context, let request, let mutation):
            try serializer.serialize_variant_index(value: 11)
            try context.serialize(serializer: serializer)
            try request.serialize(serializer: serializer)
            try mutation.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ResourceContext.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .refresh
        case 2:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .selectHost(x)
        case 3:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .selectProvider(x)
        case 4:
            let request = try ResourceRequest.deserialize(deserializer: deserializer)
            let mutation = try ResourceMutation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .execute(request: request, mutation: mutation)
        case 5:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .retry(x)
        case 6:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .checkStatus(x)
        case 7:
            let x = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .advanceClock(x)
        case 8:
            try deserializer.decrease_container_depth()
            return .suspend
        case 9:
            try deserializer.decrease_container_depth()
            return .reconnect
        case 10:
            try deserializer.decrease_container_depth()
            return .disconnect
        case 11:
            let context = try ResourceContext.deserialize(deserializer: deserializer)
            let request = try ResourceRequest.deserialize(deserializer: deserializer)
            let mutation = try ResourceMutation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .restore(context: context, request: request, mutation: mutation)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Relevant independently revocable permissions for the authenticated audience.
public struct ResourceGrant: Hashable, Equatable {
    /// Non-reusable grant identity.
    public var id: String
    /// Current coordination revision.
    public var revision: UInt64
    /// Host or provider scope; ownership never substitutes for this grant.
    public var scope: ResourceScope
    /// Explicit permissions; no permission implies another.
    public var permissions: [ResourcePermission]
    /// Exclusive authority-clock grant expiry.
    public var expiresAtMs: UInt64?
    /// False after revocation, including on an already-open connection.
    public var active: Bool

    public init(id: String, revision: UInt64, scope: ResourceScope, permissions: [ResourcePermission], expiresAtMs: UInt64?, active: Bool) {
        self.id = id
        self.revision = revision
        self.scope = scope
        self.permissions = permissions
        self.expiresAtMs = expiresAtMs
        self.active = active
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_u64(value: self.revision)
        try self.scope.serialize(serializer: serializer)
        try serializeArray(value: self.permissions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.expiresAtMs, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializer.serialize_bool(value: self.active)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceGrant {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let scope = try ResourceScope.deserialize(deserializer: deserializer)
        let permissions = try deserializeArray(deserializer: deserializer) { deserializer in
            try ResourcePermission.deserialize(deserializer: deserializer)
        }
        let expiresAtMs = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let active = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return ResourceGrant(id: id, revision: revision, scope: scope, permissions: permissions, expiresAtMs: expiresAtMs, active: active)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceGrant {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Runtime/provider health with an exclusive freshness deadline.
public struct ResourceHealth: Hashable, Equatable {
    /// Last reported reachability.
    public var availability: ResourceAvailability
    /// Producer observation time in Unix milliseconds.
    public var observedAtMs: UInt64
    /// Exclusive authority-aligned freshness deadline.
    public var validUntilMs: UInt64

    public init(availability: ResourceAvailability, observedAtMs: UInt64, validUntilMs: UInt64) {
        self.availability = availability
        self.observedAtMs = observedAtMs
        self.validUntilMs = validUntilMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.availability.serialize(serializer: serializer)
        try serializer.serialize_u64(value: self.observedAtMs)
        try serializer.serialize_u64(value: self.validUntilMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceHealth {
        try deserializer.increase_container_depth()
        let availability = try ResourceAvailability.deserialize(deserializer: deserializer)
        let observedAtMs = try deserializer.deserialize_u64()
        let validUntilMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return ResourceHealth(availability: availability, observedAtMs: observedAtMs, validUntilMs: validUntilMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceHealth {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared directory load state. A failed refresh retains rows with unknown health.
indirect public enum ResourceLoadState: Hashable, Equatable {
    /// No resource context selected.
    case idle
    /// A replacement is pending; mutation actions are disabled.
    case loading
    /// Authorized resource discovery is current.
    case ready
    /// Delivery continuity is lost; pending mutations require status recovery.
    case suspended
    /// The host reported an error or returned invalid data.
    case failed(ResourceError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .suspended:
            try serializer.serialize_variant_index(value: 3)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceLoadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            try deserializer.decrease_container_depth()
            return .suspended
        case 4:
            let x = try ResourceError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceLoadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceLoadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Immutable intent sent to an authenticated runtime adapter.
indirect public enum ResourceMutation: Hashable, Equatable {
    /// Connect to compute without granting file, process or session access.
    case connectHost(hostId: String)
    /// Ask the target runtime to authorize and adopt a provider-qualified model.
    case selectModel(target: ModelTarget, model: ModelKey)
    /// Ask the runtime to install and serve one supported catalog package.
    case installModel(ModelPackage)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connectHost(let hostId):
            try serializer.serialize_variant_index(value: 0)
            try serializer.serialize_str(value: hostId)
        case .selectModel(let target, let model):
            try serializer.serialize_variant_index(value: 1)
            try target.serialize(serializer: serializer)
            try model.serialize(serializer: serializer)
        case .installModel(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceMutation {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let hostId = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .connectHost(hostId: hostId)
        case 1:
            let target = try ModelTarget.deserialize(deserializer: deserializer)
            let model = try ModelKey.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .selectModel(target: target, model: model)
        case 2:
            let x = try ModelPackage.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .installModel(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceMutation: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceMutation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Mutation history for the current context. A receipt stays pending until a
/// runtime reports a terminal stage; effect failures preserve any last known fact.
public struct ResourceMutationView: Hashable, Equatable {
    /// Original persisted retry identity and deadline.
    public var request: ResourceRequest
    /// Exact original intent.
    public var mutation: ResourceMutation
    /// Last authenticated action fact, absent before a confirmed response.
    public var progress: ResourceProgress?
    /// True until runtime success or terminal runtime failure is confirmed.
    public var pending: Bool
    /// Whether a mutation/status effect is currently awaiting its response.
    public var inFlight: Bool
    /// Last transport or reconciliation error, separate from runtime failure.
    public var error: ResourceError?
    /// Safe recovery controls currently available.
    public var recovery: [ResourceRecoveryAction]

    public init(request: ResourceRequest, mutation: ResourceMutation, progress: ResourceProgress?, pending: Bool, inFlight: Bool, error: ResourceError?, recovery: [ResourceRecoveryAction]) {
        self.request = request
        self.mutation = mutation
        self.progress = progress
        self.pending = pending
        self.inFlight = inFlight
        self.error = error
        self.recovery = recovery
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.request.serialize(serializer: serializer)
        try self.mutation.serialize(serializer: serializer)
        try serializeOption(value: self.progress, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_bool(value: self.pending)
        try serializer.serialize_bool(value: self.inFlight)
        try serializeOption(value: self.error, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.recovery, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceMutationView {
        try deserializer.increase_container_depth()
        let request = try ResourceRequest.deserialize(deserializer: deserializer)
        let mutation = try ResourceMutation.deserialize(deserializer: deserializer)
        let progress = try deserializeOption(deserializer: deserializer) { deserializer in
            try ResourceProgress.deserialize(deserializer: deserializer)
        }
        let pending = try deserializer.deserialize_bool()
        let inFlight = try deserializer.deserialize_bool()
        let error = try deserializeOption(deserializer: deserializer) { deserializer in
            try ResourceError.deserialize(deserializer: deserializer)
        }
        let recovery = try deserializeArray(deserializer: deserializer) { deserializer in
            try ResourceRecoveryAction.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ResourceMutationView(request: request, mutation: mutation, progress: progress, pending: pending, inFlight: inFlight, error: error, recovery: recovery)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceMutationView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Workspace/audience-scoped resource effect. Runtimes recheck grants and Control
/// ownership at execution; an enabled UI action is never authorization.
public struct ResourceOperation: Hashable, Equatable {
    /// Exact authenticated adapter and workspace binding.
    public var context: ResourceContext
    /// Discovery, runtime action or reconciliation.
    public var kind: ResourceOperationKind

    public init(context: ResourceContext, kind: ResourceOperationKind) {
        self.context = context
        self.kind = kind
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.kind.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceOperation {
        try deserializer.increase_container_depth()
        let context = try ResourceContext.deserialize(deserializer: deserializer)
        let kind = try ResourceOperationKind.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ResourceOperation(context: context, kind: kind)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceOperation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Work performed by coordination or runtime adapters outside the reducer.
indirect public enum ResourceOperationKind: Hashable, Equatable {
    /// Authorized coordination discovery plus separately authenticated runtime facts.
    case snapshot
    /// Execute once or retry unchanged using the original persisted identity.
    case mutate(request: ResourceRequest, mutation: ResourceMutation)
    /// Resolve an uncertain or running action without executing it again.
    case status(ResourceRequest)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .snapshot:
            try serializer.serialize_variant_index(value: 0)
        case .mutate(let request, let mutation):
            try serializer.serialize_variant_index(value: 1)
            try request.serialize(serializer: serializer)
            try mutation.serialize(serializer: serializer)
        case .status(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceOperationKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .snapshot
        case 1:
            let request = try ResourceRequest.deserialize(deserializer: deserializer)
            let mutation = try ResourceMutation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .mutate(request: request, mutation: mutation)
        case 2:
            let x = try ResourceRequest.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .status(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceOperationKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceOperationKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Permissions represented by this module. Session grants never map to these.
indirect public enum ResourcePermission: Hashable, Equatable {
    /// Establish an independently authorized compute connection.
    case connectHost
    /// Install/serve models on the specified host.
    case installModel
    /// Use models exposed by the specified provider.
    case useModels

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connectHost:
            try serializer.serialize_variant_index(value: 0)
        case .installModel:
            try serializer.serialize_variant_index(value: 1)
        case .useModels:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourcePermission {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .connectHost
        case 1:
            try deserializer.decrease_container_depth()
            return .installModel
        case 2:
            try deserializer.decrease_container_depth()
            return .useModels
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourcePermission: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourcePermission {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Retained action fact, authenticated and correlated by the host adapter.
public struct ResourceProgress: Hashable, Equatable {
    /// Exact workspace and authenticated audience of the original action.
    public var context: ResourceContext
    /// Original immutable retry identity and deadline.
    public var request: ResourceRequest
    /// Increasing action revision, independent of coordination positions.
    public var revision: UInt64
    /// Last confirmed stage, preserved on replay.
    public var stage: ResourceActionStage

    public init(context: ResourceContext, request: ResourceRequest, revision: UInt64, stage: ResourceActionStage) {
        self.context = context
        self.request = request
        self.revision = revision
        self.stage = stage
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.request.serialize(serializer: serializer)
        try serializer.serialize_u64(value: self.revision)
        try self.stage.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceProgress {
        try deserializer.increase_container_depth()
        let context = try ResourceContext.deserialize(deserializer: deserializer)
        let request = try ResourceRequest.deserialize(deserializer: deserializer)
        let revision = try deserializer.deserialize_u64()
        let stage = try ResourceActionStage.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ResourceProgress(context: context, request: request, revision: revision, stage: stage)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceProgress {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Safe next step for an existing action, always retaining its original identity.
indirect public enum ResourceRecoveryAction: Hashable, Equatable {
    /// Look up a running or uncertain result; never resubmit it.
    case checkStatus
    /// Retry only when the adapter explicitly permits the unchanged request.
    case retry

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .checkStatus:
            try serializer.serialize_variant_index(value: 0)
        case .retry:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceRecoveryAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .checkStatus
        case 1:
            try deserializer.decrease_container_depth()
            return .retry
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceRecoveryAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceRecoveryAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host-persisted retry identity, independent of a Crux continuation token.
public struct ResourceRequest: Hashable, Equatable {
    /// Unique for this contributor/workspace across mutation kinds.
    public var requestId: String
    /// Original first-receipt deadline, in authority-clock Unix milliseconds.
    public var expiresAtMs: UInt64

    public init(requestId: String, expiresAtMs: UInt64) {
        self.requestId = requestId
        self.expiresAtMs = expiresAtMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.requestId)
        try serializer.serialize_u64(value: self.expiresAtMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceRequest {
        try deserializer.increase_container_depth()
        let requestId = try deserializer.deserialize_str()
        let expiresAtMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return ResourceRequest(requestId: requestId, expiresAtMs: expiresAtMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceRequest {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Generated-shell result with the same binary layout as [`ResourceOutput`].
indirect public enum ResourceResponse: Hashable, Equatable {
    /// Successful host response.
    case ok(ResourceResult)
    /// Safe host failure.
    case err(ResourceError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ResourceResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try ResourceError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Result of one resource effect.
indirect public enum ResourceResult: Hashable, Equatable {
    /// Authorized replacement; missing resources are removed from this scope.
    case snapshot(ResourceSnapshot)
    /// Durable receipt or authenticated runtime action fact.
    case progress(ResourceProgress)
    /// No retained result. This cannot establish that an action never executed.
    case unknown

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .snapshot(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .progress(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .unknown:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try ResourceSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .snapshot(x)
        case 1:
            let x = try ResourceProgress.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .progress(x)
        case 2:
            try deserializer.decrease_container_depth()
            return .unknown
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider/runtime retry advice. Uncertainty never allocates a new identity.
indirect public enum ResourceRetryAdvice: Hashable, Equatable {
    /// No execution retry is permitted.
    case never
    /// Retry the original identity, deadline and payload only.
    case sameRequest(notBeforeMs: UInt64?)
    /// Query the original action's status before deciding what happened.
    case queryStatus

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .never:
            try serializer.serialize_variant_index(value: 0)
        case .sameRequest(let notBeforeMs):
            try serializer.serialize_variant_index(value: 1)
            try serializeOption(value: notBeforeMs, serializer: serializer) { value, serializer in
                try serializer.serialize_u64(value: value)
            }
        case .queryStatus:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceRetryAdvice {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .never
        case 1:
            let notBeforeMs = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u64()
            }
            try deserializer.decrease_container_depth()
            return .sameRequest(notBeforeMs: notBeforeMs)
        case 2:
            try deserializer.decrease_container_depth()
            return .queryStatus
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceRetryAdvice: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceRetryAdvice {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Runtime facts supplied alongside coordination discovery. Empty in production
/// until real adapters are connected; development fixtures use the same contract.
public struct ResourceRuntimeInfo: Hashable, Equatable {
    /// Connected adapters, independent of grants or resource registration.
    public var capabilities: ResourceCapabilities
    /// Authorized session model choices supplied by their runtimes.
    public var selections: [ModelSelection]
    /// Supported local model installation paths.
    public var packages: [ModelPackage]
    /// Authenticated controller observation, separate from its ownership lease.
    public var controller: ControllerRuntime?

    public init(capabilities: ResourceCapabilities, selections: [ModelSelection], packages: [ModelPackage], controller: ControllerRuntime?) {
        self.capabilities = capabilities
        self.selections = selections
        self.packages = packages
        self.controller = controller
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.capabilities.serialize(serializer: serializer)
        try serializeArray(value: self.selections, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.packages, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.controller, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceRuntimeInfo {
        try deserializer.increase_container_depth()
        let capabilities = try ResourceCapabilities.deserialize(deserializer: deserializer)
        let selections = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelSelection.deserialize(deserializer: deserializer)
        }
        let packages = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelPackage.deserialize(deserializer: deserializer)
        }
        let controller = try deserializeOption(deserializer: deserializer) { deserializer in
            try ControllerRuntime.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ResourceRuntimeInfo(capabilities: capabilities, selections: selections, packages: packages, controller: controller)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceRuntimeInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Permission target within the current workspace.
indirect public enum ResourceScope: Hashable, Equatable {
    /// Compute permission target.
    case host(String)
    /// Model-provider permission target.
    case provider(String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .host(let x):
            try serializer.serialize_variant_index(value: 0)
            try serializer.serialize_str(value: x)
        case .provider(let x):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: x)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceScope {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .host(x)
        case 1:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .provider(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for ResourceScope: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceScope {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Consistent authorized discovery replacement, with separate runtime facts.
public struct ResourceSnapshot: Hashable, Equatable {
    /// Exact adapter/workspace/audience binding of the request.
    public var context: ResourceContext
    /// Provider-issued visibility generation.
    public var streamId: String
    /// Scanned coordination position, not runtime execution order.
    public var position: UInt64
    /// Current provider-aligned clock for health and lease expiry.
    public var nowMs: UInt64
    /// Membership revocation disables every action regardless of resource grants.
    public var memberActive: Bool
    /// Workspace-bound compute publications.
    public var hosts: [ComputeHostInfo]
    /// Workspace-bound provider publications.
    public var providers: [ModelProviderInfo]
    /// Provider-qualified published models.
    public var models: [ServedModelInfo]
    /// Only the authenticated audience's compute/provider grants.
    public var grants: [ResourceGrant]
    /// Durable workspace controller assignment and epoch watermark.
    public var controller: ControllerOwnership
    /// Separate runtime capabilities and observations.
    public var runtime: ResourceRuntimeInfo

    public init(context: ResourceContext, streamId: String, position: UInt64, nowMs: UInt64, memberActive: Bool, hosts: [ComputeHostInfo], providers: [ModelProviderInfo], models: [ServedModelInfo], grants: [ResourceGrant], controller: ControllerOwnership, runtime: ResourceRuntimeInfo) {
        self.context = context
        self.streamId = streamId
        self.position = position
        self.nowMs = nowMs
        self.memberActive = memberActive
        self.hosts = hosts
        self.providers = providers
        self.models = models
        self.grants = grants
        self.controller = controller
        self.runtime = runtime
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.streamId)
        try serializer.serialize_u64(value: self.position)
        try serializer.serialize_u64(value: self.nowMs)
        try serializer.serialize_bool(value: self.memberActive)
        try serializeArray(value: self.hosts, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.providers, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.models, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.grants, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.controller.serialize(serializer: serializer)
        try self.runtime.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceSnapshot {
        try deserializer.increase_container_depth()
        let context = try ResourceContext.deserialize(deserializer: deserializer)
        let streamId = try deserializer.deserialize_str()
        let position = try deserializer.deserialize_u64()
        let nowMs = try deserializer.deserialize_u64()
        let memberActive = try deserializer.deserialize_bool()
        let hosts = try deserializeArray(deserializer: deserializer) { deserializer in
            try ComputeHostInfo.deserialize(deserializer: deserializer)
        }
        let providers = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelProviderInfo.deserialize(deserializer: deserializer)
        }
        let models = try deserializeArray(deserializer: deserializer) { deserializer in
            try ServedModelInfo.deserialize(deserializer: deserializer)
        }
        let grants = try deserializeArray(deserializer: deserializer) { deserializer in
            try ResourceGrant.deserialize(deserializer: deserializer)
        }
        let controller = try ControllerOwnership.deserialize(deserializer: deserializer)
        let runtime = try ResourceRuntimeInfo.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ResourceSnapshot(context: context, streamId: streamId, position: position, nowMs: nowMs, memberActive: memberActive, hosts: hosts, providers: providers, models: models, grants: grants, controller: controller, runtime: runtime)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared compute/model/controller screen state for every client surface.
public struct ResourceViewModel: Hashable, Equatable {
    /// Current workspace/provider/audience, if connected.
    public var context: ResourceContext?
    /// Discovery load/error state.
    public var load: ResourceLoadState
    /// Runtime capabilities; unavailable until connected and discovery is current.
    public var capabilities: ResourceCapabilities
    /// Local host navigation, not a runtime connection or compute grant.
    public var selectedHost: String?
    /// Local provider navigation, not runtime model adoption.
    public var selectedProvider: String?
    /// Compute publications with effective availability and actions.
    public var hosts: [ComputeHostView]
    /// Provider publications with effective availability and actions.
    public var providers: [ModelProviderView]
    /// Published models and exact allowed selection targets.
    public var models: [ServedModelView]
    /// Last runtime-confirmed choices, preserved while another choice is pending.
    public var selections: [ModelSelection]
    /// Runtime-supplied installation catalog and allowed installation actions.
    public var packages: [ModelPackageView]
    /// Controller assignment, runtime phase and health.
    public var controller: ControllerView
    /// Current-context mutations with independent progress/errors/recovery.
    public var mutations: [ResourceMutationView]
    /// Invalid local action feedback.
    public var actionError: ResourceError?

    public init(context: ResourceContext?, load: ResourceLoadState, capabilities: ResourceCapabilities, selectedHost: String?, selectedProvider: String?, hosts: [ComputeHostView], providers: [ModelProviderView], models: [ServedModelView], selections: [ModelSelection], packages: [ModelPackageView], controller: ControllerView, mutations: [ResourceMutationView], actionError: ResourceError?) {
        self.context = context
        self.load = load
        self.capabilities = capabilities
        self.selectedHost = selectedHost
        self.selectedProvider = selectedProvider
        self.hosts = hosts
        self.providers = providers
        self.models = models
        self.selections = selections
        self.packages = packages
        self.controller = controller
        self.mutations = mutations
        self.actionError = actionError
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.context, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.load.serialize(serializer: serializer)
        try self.capabilities.serialize(serializer: serializer)
        try serializeOption(value: self.selectedHost, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.selectedProvider, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeArray(value: self.hosts, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.providers, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.models, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.selections, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.packages, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.controller.serialize(serializer: serializer)
        try serializeArray(value: self.mutations, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.actionError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ResourceViewModel {
        try deserializer.increase_container_depth()
        let context = try deserializeOption(deserializer: deserializer) { deserializer in
            try ResourceContext.deserialize(deserializer: deserializer)
        }
        let load = try ResourceLoadState.deserialize(deserializer: deserializer)
        let capabilities = try ResourceCapabilities.deserialize(deserializer: deserializer)
        let selectedHost = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let selectedProvider = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let hosts = try deserializeArray(deserializer: deserializer) { deserializer in
            try ComputeHostView.deserialize(deserializer: deserializer)
        }
        let providers = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelProviderView.deserialize(deserializer: deserializer)
        }
        let models = try deserializeArray(deserializer: deserializer) { deserializer in
            try ServedModelView.deserialize(deserializer: deserializer)
        }
        let selections = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelSelection.deserialize(deserializer: deserializer)
        }
        let packages = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelPackageView.deserialize(deserializer: deserializer)
        }
        let controller = try ControllerView.deserialize(deserializer: deserializer)
        let mutations = try deserializeArray(deserializer: deserializer) { deserializer in
            try ResourceMutationView.deserialize(deserializer: deserializer)
        }
        let actionError = try deserializeOption(deserializer: deserializer) { deserializer in
            try ResourceError.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ResourceViewModel(context: context, load: load, capabilities: capabilities, selectedHost: selectedHost, selectedProvider: selectedProvider, hosts: hosts, providers: providers, models: models, selections: selections, packages: packages, controller: controller, mutations: mutations, actionError: actionError)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ResourceViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One byte match with its source operation and field identity.
public struct SearchMatch: Hashable, Equatable {
    /// Complete matching observation, including item identity and attribution.
    public var observation: Observation
    /// Matching fields in recorded order.
    public var fields: [MatchRange]

    public init(observation: Observation, fields: [MatchRange]) {
        self.observation = observation
        self.fields = fields
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.observation.serialize(serializer: serializer)
        try serializeArray(value: self.fields, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SearchMatch {
        try deserializer.increase_container_depth()
        let observation = try Observation.deserialize(deserializer: deserializer)
        let fields = try deserializeArray(deserializer: deserializer) { deserializer in
            try MatchRange.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return SearchMatch(observation: observation, fields: fields)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SearchMatch {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Search results distinguish no match from unsearchable content.
public struct SearchPage: Hashable, Equatable {
    /// Known matches only.
    public var matches: [SearchMatch]
    /// Fields for which search could not inspect complete content.
    public var unavailable: [FieldContent]
    /// Candidate count including nonmatches and gaps.
    public var scanned: UInt32
    /// Continue even when there were zero matches.
    public var nextAfter: String?

    public init(matches: [SearchMatch], unavailable: [FieldContent], scanned: UInt32, nextAfter: String?) {
        self.matches = matches
        self.unavailable = unavailable
        self.scanned = scanned
        self.nextAfter = nextAfter
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeArray(value: self.matches, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.unavailable, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.serialize_u32(value: self.scanned)
        try serializeOption(value: self.nextAfter, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SearchPage {
        try deserializer.increase_container_depth()
        let matches = try deserializeArray(deserializer: deserializer) { deserializer in
            try SearchMatch.deserialize(deserializer: deserializer)
        }
        let unavailable = try deserializeArray(deserializer: deserializer) { deserializer in
            try FieldContent.deserialize(deserializer: deserializer)
        }
        let scanned = try deserializer.deserialize_u32()
        let nextAfter = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return SearchPage(matches: matches, unavailable: unavailable, scanned: scanned, nextAfter: nextAfter)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SearchPage {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Search state independent of row locations, scroll requests or mounted content.
public struct SearchView: Hashable, Equatable {
    /// Exact submitted literal; whitespace is meaningful.
    public var text: String
    /// Scan progress, including continuation through zero-hit pages.
    public var paging: Paging
    /// Match order supplied by the engine.
    public var matches: [MatchView]
    /// Unsearched fields prevent a false claim of complete absence.
    public var unavailable: [FieldContent]
    /// Index into matches, with no implied rendered row position.
    public var cursor: UInt32?

    public init(text: String, paging: Paging, matches: [MatchView], unavailable: [FieldContent], cursor: UInt32?) {
        self.text = text
        self.paging = paging
        self.matches = matches
        self.unavailable = unavailable
        self.cursor = cursor
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.text)
        try self.paging.serialize(serializer: serializer)
        try serializeArray(value: self.matches, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.unavailable, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.cursor, serializer: serializer) { value, serializer in
            try serializer.serialize_u32(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SearchView {
        try deserializer.increase_container_depth()
        let text = try deserializer.deserialize_str()
        let paging = try Paging.deserialize(deserializer: deserializer)
        let matches = try deserializeArray(deserializer: deserializer) { deserializer in
            try MatchView.deserialize(deserializer: deserializer)
        }
        let unavailable = try deserializeArray(deserializer: deserializer) { deserializer in
            try FieldContent.deserialize(deserializer: deserializer)
        }
        let cursor = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        try deserializer.decrease_container_depth()
        return SearchView(text: text, paging: paging, matches: matches, unavailable: unavailable, cursor: cursor)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SearchView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Logical selection with an optional operation ID for inspecting its stored bytes.
public struct Selected: Hashable, Equatable {
    /// Stable logical item key. Unknown legacy records use their observation ID.
    public var item: String?
    /// Exact observation explicitly selected by the user, if any.
    public var observation: String?

    public init(item: String?, observation: String?) {
        self.item = item
        self.observation = observation
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.item, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.observation, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> Selected {
        try deserializer.increase_container_depth()
        let item = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let observation = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return Selected(item: item, observation: observation)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> Selected {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Published serving model; a directory entry does not establish installation.
public struct ServedModelInfo: Hashable, Equatable {
    /// Provider-qualified identity.
    public var key: ModelKey
    /// Display label.
    public var name: String
    /// Workspace publication revision.
    public var revision: UInt64
    /// Advertised modalities.
    public var features: [ModelFeature]
    /// Last reported inference health.
    public var health: ResourceHealth

    public init(key: ModelKey, name: String, revision: UInt64, features: [ModelFeature], health: ResourceHealth) {
        self.key = key
        self.name = name
        self.revision = revision
        self.features = features
        self.health = health
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.key.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_u64(value: self.revision)
        try serializeArray(value: self.features, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.health.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ServedModelInfo {
        try deserializer.increase_container_depth()
        let key = try ModelKey.deserialize(deserializer: deserializer)
        let name = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let features = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelFeature.deserialize(deserializer: deserializer)
        }
        let health = try ResourceHealth.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ServedModelInfo(key: key, name: name, revision: revision, features: features, health: health)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ServedModelInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Provider-qualified model and exact runtime targets allowed to attempt selection.
public struct ServedModelView: Hashable, Equatable {
    /// Published model details.
    public var model: ServedModelInfo
    /// Effective model, provider and local-host health.
    public var availability: ResourceAvailability
    /// Permitted runtime targets; an empty list disables selection.
    public var selectableFor: [ModelTarget]

    public init(model: ServedModelInfo, availability: ResourceAvailability, selectableFor: [ModelTarget]) {
        self.model = model
        self.availability = availability
        self.selectableFor = selectableFor
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.model.serialize(serializer: serializer)
        try self.availability.serialize(serializer: serializer)
        try serializeArray(value: self.selectableFor, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ServedModelView {
        try deserializer.increase_container_depth()
        let model = try ServedModelInfo.deserialize(deserializer: deserializer)
        let availability = try ResourceAvailability.deserialize(deserializer: deserializer)
        let selectableFor = try deserializeArray(deserializer: deserializer) { deserializer in
            try ModelTarget.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return ServedModelView(model: model, availability: availability, selectableFor: selectableFor)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ServedModelView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Coordination acknowledgement only; neither variant confirms execution.
indirect public enum SessionAcknowledgement: Hashable, Equatable {
    /// Prompt durably received for forwarding.
    case received(SessionReceipt)
    /// Metadata committed; read through the cursor before presenting new grants.
    case committed(receipt: SessionReceipt, committedAtMs: UInt64, through: SessionCursor)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .received(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .committed(let receipt, let committedAtMs, let through):
            try serializer.serialize_variant_index(value: 1)
            try receipt.serialize(serializer: serializer)
            try serializer.serialize_u64(value: committedAtMs)
            try through.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionAcknowledgement {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SessionReceipt.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .received(x)
        case 1:
            let receipt = try SessionReceipt.deserialize(deserializer: deserializer)
            let committedAtMs = try deserializer.deserialize_u64()
            let through = try SessionCursor.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .committed(receipt: receipt, committedAtMs: committedAtMs, through: through)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionAcknowledgement: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionAcknowledgement {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Runtime and coordination work remain distinct at the host boundary.
indirect public enum SessionAction: Hashable, Equatable {
    /// Read an authorized consistent snapshot and explicit logical session bindings.
    case snapshot
    /// Await buffered or retained changes after a durable cursor; never busy-poll.
    case watch(after: SessionCursor)
    /// Execute a retry-safe human action. The host verifies its attribution.
    case mutate(request: SessionRequest, mutation: SessionMutation)
    /// Reconcile an uncertain coordination outcome by its original key.
    case requestStatus(SessionRequestKey)
    /// Read the latest runtime fact without resubmitting input.
    case inputStatus(SessionInputRef)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .snapshot:
            try serializer.serialize_variant_index(value: 0)
        case .watch(let after):
            try serializer.serialize_variant_index(value: 1)
            try after.serialize(serializer: serializer)
        case .mutate(let request, let mutation):
            try serializer.serialize_variant_index(value: 2)
            try request.serialize(serializer: serializer)
            try mutation.serialize(serializer: serializer)
        case .requestStatus(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        case .inputStatus(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .snapshot
        case 1:
            let after = try SessionCursor.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .watch(after: after)
        case 2:
            let request = try SessionRequest.deserialize(deserializer: deserializer)
            let mutation = try SessionMutation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .mutate(request: request, mutation: mutation)
        case 3:
            let x = try SessionRequestKey.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .requestStatus(x)
        case 4:
            let x = try SessionInputRef.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .inputStatus(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Separate runtime and coordination capabilities, supplied by the host.
public struct SessionCapabilities: Hashable, Equatable {
    /// Runtime session creation, including recording and directory registration.
    public var create: SessionCapability
    /// Delivery of attributed input to a connected runtime.
    public var input: SessionCapability
    /// Coordination participation mutations.
    public var share: SessionCapability

    public init(create: SessionCapability, input: SessionCapability, share: SessionCapability) {
        self.create = create
        self.input = input
        self.share = share
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.create.serialize(serializer: serializer)
        try self.input.serialize(serializer: serializer)
        try self.share.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionCapabilities {
        try deserializer.increase_container_depth()
        let create = try SessionCapability.deserialize(deserializer: deserializer)
        let input = try SessionCapability.deserialize(deserializer: deserializer)
        let share = try SessionCapability.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionCapabilities(create: create, input: input, share: share)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionCapabilities {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host capability availability; production adapters start unavailable.
indirect public enum SessionCapability: Hashable, Equatable {
    /// No connected adapter currently provides this operation.
    case unavailable
    /// The adapter can attempt this operation; it must still authorize each call.
    case available

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unavailable:
            try serializer.serialize_variant_index(value: 0)
        case .available:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionCapability {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 1:
            try deserializer.decrease_container_depth()
            return .available
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionCapability: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionCapability {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Relevant full-state changes projected from the f20 retained event stream.
indirect public enum SessionChange: Hashable, Equatable {
    /// New directory metadata, paired with its explicit history binding.
    case session(SessionInfo)
    /// Participation grant issued, updated or revoked.
    case grant(SessionGrant)
    /// Membership changed; revocation overrides session grants immediately.
    case member(MemberInfo)
    /// Runtime-confirmed attributed input state.
    case input(SessionInputUpdate)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .session(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .grant(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .member(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .input(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionChange {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SessionInfo.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .session(x)
        case 1:
            let x = try SessionGrant.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .grant(x)
        case 2:
            let x = try MemberInfo.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .member(x)
        case 3:
            let x = try SessionInputUpdate.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .input(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionChange: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionChange {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One retained session-related event at a coordination position.
public struct SessionChangeEvent: Hashable, Equatable {
    /// Durable event position; not prompt order.
    public var position: UInt64
    /// Full new state, validated before advancing the cursor.
    public var change: SessionChange

    public init(position: UInt64, change: SessionChange) {
        self.position = position
        self.change = change
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u64(value: self.position)
        try self.change.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionChangeEvent {
        try deserializer.increase_container_depth()
        let position = try deserializer.deserialize_u64()
        let change = try SessionChange.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionChangeEvent(position: position, change: change)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionChangeEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Atomic projected catch-up page, including a scanned-through boundary.
public struct SessionChanges: Hashable, Equatable {
    /// Echo of the requested exclusive cursor.
    public var after: SessionCursor
    /// Scanned-through boundary, possibly beyond the last relevant event.
    public var through: SessionCursor
    /// Strictly increasing relevant events; unrelated f20 records may be filtered.
    public var events: [SessionChangeEvent]
    /// Current provider clock for expiry checks.
    public var nowMs: UInt64

    public init(after: SessionCursor, through: SessionCursor, events: [SessionChangeEvent], nowMs: UInt64) {
        self.after = after
        self.through = through
        self.events = events
        self.nowMs = nowMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.after.serialize(serializer: serializer)
        try self.through.serialize(serializer: serializer)
        try serializeArray(value: self.events, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.nowMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionChanges {
        try deserializer.increase_container_depth()
        let after = try SessionCursor.deserialize(deserializer: deserializer)
        let through = try SessionCursor.deserialize(deserializer: deserializer)
        let events = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionChangeEvent.deserialize(deserializer: deserializer)
        }
        let nowMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return SessionChanges(after: after, through: through, events: events, nowMs: nowMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionChanges {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Terminal runtime result, independent of transport delivery success.
indirect public enum SessionCompletion: Hashable, Equatable {
    /// Runtime confirmed successful processing.
    case succeeded
    /// Runtime confirmed failure, possibly after partial processing.
    case failed(SessionError)
    /// Runtime confirmed cancellation, possibly after partial processing.
    case cancelled

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .succeeded:
            try serializer.serialize_variant_index(value: 0)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .cancelled:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionCompletion {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .succeeded
        case 1:
            let x = try SessionError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        case 2:
            try deserializer.decrease_container_depth()
            return .cancelled
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionCompletion: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionCompletion {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One provider, authenticated audience and explicit workspace/chain binding.
public struct SessionContext: Hashable, Equatable {
    /// Configured coordination connection, not a credential.
    public var provider: String
    /// Stable workspace identity.
    public var workspaceId: String
    /// Authenticated audience; changing it retires all outstanding work.
    public var contributorId: String
    /// Engine-issued logical chain reference.
    public var chain: String
    /// Standalone or managed adapter route.
    public var mode: WorkspaceMode

    public init(provider: String, workspaceId: String, contributorId: String, chain: String, mode: WorkspaceMode) {
        self.provider = provider
        self.workspaceId = workspaceId
        self.contributorId = contributorId
        self.chain = chain
        self.mode = mode
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.provider)
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.chain)
        try self.mode.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionContext {
        try deserializer.increase_container_depth()
        let provider = try deserializer.deserialize_str()
        let workspaceId = try deserializer.deserialize_str()
        let contributorId = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        let mode = try WorkspaceMode.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionContext(provider: provider, workspaceId: workspaceId, contributorId: contributorId, chain: chain, mode: mode)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionContext {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Actual authenticated human or service, independent of resource ownership.
public struct SessionContributor: Hashable, Equatable {
    /// Stable contributor identity.
    public var contributorId: String
    /// Verified authentication namespace, without token material.
    public var issuer: String
    /// Immutable subject at that issuer.
    public var subject: String

    public init(contributorId: String, issuer: String, subject: String) {
        self.contributorId = contributorId
        self.issuer = issuer
        self.subject = subject
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.issuer)
        try serializer.serialize_str(value: self.subject)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionContributor {
        try deserializer.increase_container_depth()
        let contributorId = try deserializer.deserialize_str()
        let issuer = try deserializer.deserialize_str()
        let subject = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return SessionContributor(contributorId: contributorId, issuer: issuer, subject: subject)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionContributor {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Durable coordination cursor, separate from runtime input order and timestamps.
public struct SessionCursor: Hashable, Equatable {
    /// Workspace scope.
    public var workspaceId: String
    /// Authorized audience.
    public var contributorId: String
    /// Provider-issued visibility generation.
    public var streamId: String
    /// Exclusive scanned-through position.
    public var position: UInt64

    public init(workspaceId: String, contributorId: String, streamId: String, position: UInt64) {
        self.workspaceId = workspaceId
        self.contributorId = contributorId
        self.streamId = streamId
        self.position = position
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.streamId)
        try serializer.serialize_u64(value: self.position)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionCursor {
        try deserializer.increase_container_depth()
        let workspaceId = try deserializer.deserialize_str()
        let contributorId = try deserializer.deserialize_str()
        let streamId = try deserializer.deserialize_str()
        let position = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return SessionCursor(workspaceId: workspaceId, contributorId: contributorId, streamId: streamId, position: position)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionCursor {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Runtime-authored acceptance and order; order never comes from a local queue.
public struct SessionDelivery: Hashable, Equatable {
    /// Runtime's durable acceptance time.
    public var acceptedAtMs: UInt64
    /// Positive session-wide delivery order, stable across runtime relocation.
    public var order: UInt64
    /// Runtime's durable order-assignment time.
    public var orderedAtMs: UInt64

    public init(acceptedAtMs: UInt64, order: UInt64, orderedAtMs: UInt64) {
        self.acceptedAtMs = acceptedAtMs
        self.order = order
        self.orderedAtMs = orderedAtMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u64(value: self.acceptedAtMs)
        try serializer.serialize_u64(value: self.order)
        try serializer.serialize_u64(value: self.orderedAtMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionDelivery {
        try deserializer.increase_container_depth()
        let acceptedAtMs = try deserializer.deserialize_u64()
        let order = try deserializer.deserialize_u64()
        let orderedAtMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return SessionDelivery(acceptedAtMs: acceptedAtMs, order: order, orderedAtMs: orderedAtMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionDelivery {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// New runner intent. The runtime allocates session, runtime and logical item IDs.
public struct SessionDraft: Hashable, Equatable {
    /// Proposed user-visible title.
    public var title: String
    /// Selected host; creation still requires independent compute authorization.
    public var hostId: String
    /// Optional existing parent directory session.
    public var parent: String?

    public init(title: String, hostId: String, parent: String?) {
        self.title = title
        self.hostId = hostId
        self.parent = parent
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.title)
        try serializer.serialize_str(value: self.hostId)
        try serializeOption(value: self.parent, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionDraft {
        try deserializer.increase_container_depth()
        let title = try deserializer.deserialize_str()
        let hostId = try deserializer.deserialize_str()
        let parent = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return SessionDraft(title: title, hostId: hostId, parent: parent)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionDraft {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Presentable operation failure; not a runtime rejection or terminal input fact.
public struct SessionError: Hashable, Equatable {
    /// Stable failure classification.
    public var code: SessionErrorCode
    /// Safe explanation, without credentials or private diagnostics.
    public var message: String
    /// Explicit retry/recovery advice.
    public var retry: SessionRetryAdvice

    public init(code: SessionErrorCode, message: String, retry: SessionRetryAdvice) {
        self.code = code
        self.message = message
        self.retry = retry
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.code.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.message)
        try self.retry.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionError {
        try deserializer.increase_container_depth()
        let code = try SessionErrorCode.deserialize(deserializer: deserializer)
        let message = try deserializer.deserialize_str()
        let retry = try SessionRetryAdvice.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionError(code: code, message: message, retry: retry)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionError {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Portable f20 failure classifications plus client-side invalid selections.
indirect public enum SessionErrorCode: Hashable, Equatable {
    /// Invalid payload or identity binding.
    case invalidRequest
    /// Unsupported protocol version.
    case unsupportedVersion
    /// Adapter does not implement the operation.
    case unsupportedOperation
    /// Missing or invalid authenticated connection.
    case unauthenticated
    /// Current policy or participation forbids the action.
    case forbidden
    /// Resource absent or no longer visible.
    case notFound
    /// Incompatible current entity state.
    case conflict
    /// Optimistic metadata precondition failed.
    case staleRevision
    /// Control fencing is no longer current.
    case staleControl
    /// Retry key reused with changed semantic content.
    case idempotencyConflict
    /// First-receipt deadline or retention elapsed.
    case requestExpired
    /// Recovery scope does not match.
    case cursorScopeMismatch
    /// Temporary runtime/provider unavailability.
    case unavailable
    /// Provider requires waiting before retry.
    case rateLimited
    /// Client action has no valid current target.
    case invalidSelection

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .invalidRequest:
            try serializer.serialize_variant_index(value: 0)
        case .unsupportedVersion:
            try serializer.serialize_variant_index(value: 1)
        case .unsupportedOperation:
            try serializer.serialize_variant_index(value: 2)
        case .unauthenticated:
            try serializer.serialize_variant_index(value: 3)
        case .forbidden:
            try serializer.serialize_variant_index(value: 4)
        case .notFound:
            try serializer.serialize_variant_index(value: 5)
        case .conflict:
            try serializer.serialize_variant_index(value: 6)
        case .staleRevision:
            try serializer.serialize_variant_index(value: 7)
        case .staleControl:
            try serializer.serialize_variant_index(value: 8)
        case .idempotencyConflict:
            try serializer.serialize_variant_index(value: 9)
        case .requestExpired:
            try serializer.serialize_variant_index(value: 10)
        case .cursorScopeMismatch:
            try serializer.serialize_variant_index(value: 11)
        case .unavailable:
            try serializer.serialize_variant_index(value: 12)
        case .rateLimited:
            try serializer.serialize_variant_index(value: 13)
        case .invalidSelection:
            try serializer.serialize_variant_index(value: 14)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionErrorCode {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .invalidRequest
        case 1:
            try deserializer.decrease_container_depth()
            return .unsupportedVersion
        case 2:
            try deserializer.decrease_container_depth()
            return .unsupportedOperation
        case 3:
            try deserializer.decrease_container_depth()
            return .unauthenticated
        case 4:
            try deserializer.decrease_container_depth()
            return .forbidden
        case 5:
            try deserializer.decrease_container_depth()
            return .notFound
        case 6:
            try deserializer.decrease_container_depth()
            return .conflict
        case 7:
            try deserializer.decrease_container_depth()
            return .staleRevision
        case 8:
            try deserializer.decrease_container_depth()
            return .staleControl
        case 9:
            try deserializer.decrease_container_depth()
            return .idempotencyConflict
        case 10:
            try deserializer.decrease_container_depth()
            return .requestExpired
        case 11:
            try deserializer.decrease_container_depth()
            return .cursorScopeMismatch
        case 12:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 13:
            try deserializer.decrease_container_depth()
            return .rateLimited
        case 14:
            try deserializer.decrease_container_depth()
            return .invalidSelection
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionErrorCode: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionErrorCode {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client intents; runtime and coordination facts enter through host results only.
indirect public enum SessionEvent: Hashable, Equatable {
    /// Connect an explicit provider, audience and workspace/chain binding.
    case connect(SessionContext)
    /// Reconcile from a fresh snapshot, preserving same-context selection/input.
    case refresh
    /// Select an owned/invited session, or clear selection.
    case select(String?)
    /// Create a runner through the host's connected runtime adapter.
    case create(id: SessionMutationId, draft: SessionDraft)
    /// Submit exact text to the selected session as the authenticated contributor.
    case submit(id: SessionMutationId, text: String)
    /// Share the selected session using an explicit participation grant.
    case invite(id: SessionMutationId, grantId: String, grantee: String, permissions: [SessionPermission], expiresAtMs: UInt64?)
    /// Revoke an existing grant on the selected session.
    case revoke(id: SessionMutationId, grantId: String)
    /// Retry an original mutation only when its returned advice permits it.
    case retry(String)
    /// Query an uncertain mutation using its original request key.
    case recover(String)
    /// Ask for the current runtime fact for a known input with observation access.
    case refreshInput(SessionInputRef)
    /// Advance the provider-aligned clock for grant expiry and retry deadlines.
    case tick(UInt64)
    /// Detach this client's state; never stop a session or cancel its execution.
    case disconnect
    /// Restore a saved outgoing request and query its status without sending it again.
    case restore(SessionOperation)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .refresh:
            try serializer.serialize_variant_index(value: 1)
        case .select(let x):
            try serializer.serialize_variant_index(value: 2)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .create(let id, let draft):
            try serializer.serialize_variant_index(value: 3)
            try id.serialize(serializer: serializer)
            try draft.serialize(serializer: serializer)
        case .submit(let id, let text):
            try serializer.serialize_variant_index(value: 4)
            try id.serialize(serializer: serializer)
            try serializer.serialize_str(value: text)
        case .invite(let id, let grantId, let grantee, let permissions, let expiresAtMs):
            try serializer.serialize_variant_index(value: 5)
            try id.serialize(serializer: serializer)
            try serializer.serialize_str(value: grantId)
            try serializer.serialize_str(value: grantee)
            try serializeArray(value: permissions, serializer: serializer) { item, serializer in
                try item.serialize(serializer: serializer)
            }
            try serializeOption(value: expiresAtMs, serializer: serializer) { value, serializer in
                try serializer.serialize_u64(value: value)
            }
        case .revoke(let id, let grantId):
            try serializer.serialize_variant_index(value: 6)
            try id.serialize(serializer: serializer)
            try serializer.serialize_str(value: grantId)
        case .retry(let x):
            try serializer.serialize_variant_index(value: 7)
            try serializer.serialize_str(value: x)
        case .recover(let x):
            try serializer.serialize_variant_index(value: 8)
            try serializer.serialize_str(value: x)
        case .refreshInput(let x):
            try serializer.serialize_variant_index(value: 9)
            try x.serialize(serializer: serializer)
        case .tick(let x):
            try serializer.serialize_variant_index(value: 10)
            try serializer.serialize_u64(value: x)
        case .disconnect:
            try serializer.serialize_variant_index(value: 11)
        case .restore(let x):
            try serializer.serialize_variant_index(value: 12)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SessionContext.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .refresh
        case 2:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .select(x)
        case 3:
            let id = try SessionMutationId.deserialize(deserializer: deserializer)
            let draft = try SessionDraft.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .create(id: id, draft: draft)
        case 4:
            let id = try SessionMutationId.deserialize(deserializer: deserializer)
            let text = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .submit(id: id, text: text)
        case 5:
            let id = try SessionMutationId.deserialize(deserializer: deserializer)
            let grantId = try deserializer.deserialize_str()
            let grantee = try deserializer.deserialize_str()
            let permissions = try deserializeArray(deserializer: deserializer) { deserializer in
                try SessionPermission.deserialize(deserializer: deserializer)
            }
            let expiresAtMs = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u64()
            }
            try deserializer.decrease_container_depth()
            return .invite(id: id, grantId: grantId, grantee: grantee, permissions: permissions, expiresAtMs: expiresAtMs)
        case 6:
            let id = try SessionMutationId.deserialize(deserializer: deserializer)
            let grantId = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .revoke(id: id, grantId: grantId)
        case 7:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .retry(x)
        case 8:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .recover(x)
        case 9:
            let x = try SessionInputRef.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .refreshInput(x)
        case 10:
            let x = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .tick(x)
        case 11:
            try deserializer.decrease_container_depth()
            return .disconnect
        case 12:
            let x = try SessionOperation.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .restore(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One independently revocable session invitation/participation grant.
public struct SessionGrant: Hashable, Equatable {
    /// Non-reusable grant identity.
    public var id: String
    /// Shared coordination session.
    public var sessionId: String
    /// Invited contributor, independent of the owner.
    public var grantee: String
    /// Original issuing contributor.
    public var grantedBy: String
    /// Explicit session actions; compute permissions are never projected here.
    public var permissions: [SessionPermission]
    /// Exclusive authority-clock expiry, when supplied.
    public var expiresAtMs: UInt64?
    /// Authority-assigned metadata revision.
    public var revision: UInt64
    /// Active or revoked status.
    public var status: SessionGrantStatus

    public init(id: String, sessionId: String, grantee: String, grantedBy: String, permissions: [SessionPermission], expiresAtMs: UInt64?, revision: UInt64, status: SessionGrantStatus) {
        self.id = id
        self.sessionId = sessionId
        self.grantee = grantee
        self.grantedBy = grantedBy
        self.permissions = permissions
        self.expiresAtMs = expiresAtMs
        self.revision = revision
        self.status = status
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.sessionId)
        try serializer.serialize_str(value: self.grantee)
        try serializer.serialize_str(value: self.grantedBy)
        try serializeArray(value: self.permissions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.expiresAtMs, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializer.serialize_u64(value: self.revision)
        try self.status.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionGrant {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let sessionId = try deserializer.deserialize_str()
        let grantee = try deserializer.deserialize_str()
        let grantedBy = try deserializer.deserialize_str()
        let permissions = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionPermission.deserialize(deserializer: deserializer)
        }
        let expiresAtMs = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let revision = try deserializer.deserialize_u64()
        let status = try SessionGrantStatus.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionGrant(id: id, sessionId: sessionId, grantee: grantee, grantedBy: grantedBy, permissions: permissions, expiresAtMs: expiresAtMs, revision: revision, status: status)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionGrant {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Irreversible grant revocation, independent of temporary runtime availability.
indirect public enum SessionGrantStatus: Hashable, Equatable {
    /// Issued, subject to current membership and expiry.
    case active
    /// Withdrawn permanently; a new grant ID is needed to restore access.
    case revoked(atMs: UInt64, by: String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .active:
            try serializer.serialize_variant_index(value: 0)
        case .revoked(let atMs, let by):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_u64(value: atMs)
            try serializer.serialize_str(value: by)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionGrantStatus {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .active
        case 1:
            let atMs = try deserializer.deserialize_u64()
            let by = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .revoked(atMs: atMs, by: by)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionGrantStatus: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionGrantStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Directory metadata paired explicitly with its runtime and logical history item.
public struct SessionInfo: Hashable, Equatable {
    /// Reconnectable coordination session identity.
    public var id: String
    /// Owner who may manage sharing; never an implicit prompt author.
    public var owner: String
    /// User-visible title.
    public var title: String
    /// Runner or Control purpose.
    public var kind: SessionKind
    /// Coordination metadata revision, not an input revision.
    public var revision: UInt64
    /// Current authenticated runtime route.
    public var runtime: SessionRuntimeBinding
    /// Optional parent directory session.
    public var parent: String?
    /// Explicit immutable logical session binding, once a recording adapter supplies it.
    /// A live runner can exist before any recorded history is available.
    public var history: SessionItemBinding?

    public init(id: String, owner: String, title: String, kind: SessionKind, revision: UInt64, runtime: SessionRuntimeBinding, parent: String?, history: SessionItemBinding?) {
        self.id = id
        self.owner = owner
        self.title = title
        self.kind = kind
        self.revision = revision
        self.runtime = runtime
        self.parent = parent
        self.history = history
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.owner)
        try serializer.serialize_str(value: self.title)
        try self.kind.serialize(serializer: serializer)
        try serializer.serialize_u64(value: self.revision)
        try self.runtime.serialize(serializer: serializer)
        try serializeOption(value: self.parent, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.history, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionInfo {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let owner = try deserializer.deserialize_str()
        let title = try deserializer.deserialize_str()
        let kind = try SessionKind.deserialize(deserializer: deserializer)
        let revision = try deserializer.deserialize_u64()
        let runtime = try SessionRuntimeBinding.deserialize(deserializer: deserializer)
        let parent = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let history = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionItemBinding.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return SessionInfo(id: id, owner: owner, title: title, kind: kind, revision: revision, runtime: runtime, parent: parent, history: history)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Stable identity of one contributor's input in a coordination session.
public struct SessionInputRef: Hashable, Equatable {
    /// Target coordination session, not its logical history item.
    public var sessionId: String
    /// Original retry scope and contributor.
    public var request: SessionRequestKey

    public init(sessionId: String, request: SessionRequestKey) {
        self.sessionId = sessionId
        self.request = request
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.sessionId)
        try self.request.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionInputRef {
        try deserializer.increase_container_depth()
        let sessionId = try deserializer.deserialize_str()
        let request = try SessionRequestKey.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionInputRef(sessionId: sessionId, request: request)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionInputRef {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full runtime-confirmed input state; observers may skip intermediate revisions.
indirect public enum SessionInputState: Hashable, Equatable {
    /// Runtime refused the input before acceptance.
    case rejected(atMs: UInt64, error: SessionError)
    /// Runtime durably accepted the input, with order still unknown.
    case accepted(atMs: UInt64)
    /// Runtime assigned delivery order, without claiming execution started.
    case ordered(SessionDelivery)
    /// Runtime confirmed processing started.
    case running(delivery: SessionDelivery, startedAtMs: UInt64)
    /// Runtime confirmed a terminal outcome.
    case completed(delivery: SessionDelivery, completedAtMs: UInt64, outcome: SessionCompletion)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .rejected(let atMs, let error):
            try serializer.serialize_variant_index(value: 0)
            try serializer.serialize_u64(value: atMs)
            try error.serialize(serializer: serializer)
        case .accepted(let atMs):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_u64(value: atMs)
        case .ordered(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .running(let delivery, let startedAtMs):
            try serializer.serialize_variant_index(value: 3)
            try delivery.serialize(serializer: serializer)
            try serializer.serialize_u64(value: startedAtMs)
        case .completed(let delivery, let completedAtMs, let outcome):
            try serializer.serialize_variant_index(value: 4)
            try delivery.serialize(serializer: serializer)
            try serializer.serialize_u64(value: completedAtMs)
            try outcome.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionInputState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let atMs = try deserializer.deserialize_u64()
            let error = try SessionError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .rejected(atMs: atMs, error: error)
        case 1:
            let atMs = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .accepted(atMs: atMs)
        case 2:
            let x = try SessionDelivery.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ordered(x)
        case 3:
            let delivery = try SessionDelivery.deserialize(deserializer: deserializer)
            let startedAtMs = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .running(delivery: delivery, startedAtMs: startedAtMs)
        case 4:
            let delivery = try SessionDelivery.deserialize(deserializer: deserializer)
            let completedAtMs = try deserializer.deserialize_u64()
            let outcome = try SessionCompletion.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .completed(delivery: delivery, completedAtMs: completedAtMs, outcome: outcome)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionInputState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionInputState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authenticated runtime fact projected from f20's `RuntimeInputUpdate`.
public struct SessionInputUpdate: Hashable, Equatable {
    /// Original input and retry identity.
    public var input: SessionInputRef
    /// Verified original contributor, matching the input's request key.
    public var contributor: SessionContributor
    /// Authenticated producer: current binding for new reports, possibly a prior
    /// runtime for retained facts in an authorized recovery snapshot.
    public var runtimeId: String
    /// Positive monotonic input revision; unrelated to event cursor positions.
    public var revision: UInt64
    /// Full runtime state at this revision.
    public var state: SessionInputState
    /// Exact submitted text when supplied by the authenticated runtime journal.
    public var text: String?

    public init(input: SessionInputRef, contributor: SessionContributor, runtimeId: String, revision: UInt64, state: SessionInputState, text: String?) {
        self.input = input
        self.contributor = contributor
        self.runtimeId = runtimeId
        self.revision = revision
        self.state = state
        self.text = text
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.input.serialize(serializer: serializer)
        try self.contributor.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.runtimeId)
        try serializer.serialize_u64(value: self.revision)
        try self.state.serialize(serializer: serializer)
        try serializeOption(value: self.text, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionInputUpdate {
        try deserializer.increase_container_depth()
        let input = try SessionInputRef.deserialize(deserializer: deserializer)
        let contributor = try SessionContributor.deserialize(deserializer: deserializer)
        let runtimeId = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let state = try SessionInputState.deserialize(deserializer: deserializer)
        let text = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return SessionInputUpdate(input: input, contributor: contributor, runtimeId: runtimeId, revision: revision, state: state, text: text)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionInputUpdate {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Explicit mapping to an `EditChain` logical session, never an observation ID.
public struct SessionItemBinding: Hashable, Equatable {
    /// Workspace's logical chain reference.
    public var chain: String
    /// Full canonical logical session item ID allocated by the recording adapter.
    public var item: String

    public init(chain: String, item: String) {
        self.chain = chain
        self.item = item
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.chain)
        try serializer.serialize_str(value: self.item)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionItemBinding {
        try deserializer.increase_container_depth()
        let chain = try deserializer.deserialize_str()
        let item = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return SessionItemBinding(chain: chain, item: item)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionItemBinding {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Session purpose does not change input attribution.
indirect public enum SessionKind: Hashable, Equatable {
    /// Human-directed or autonomous runner.
    case runner
    /// Ambient Control session.
    case control

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .runner:
            try serializer.serialize_variant_index(value: 0)
        case .control:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .runner
        case 1:
            try deserializer.decrease_container_depth()
            return .control
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Loading/connection state independent of retained session data.
indirect public enum SessionLoadState: Hashable, Equatable {
    /// No operation requested.
    case idle
    /// Awaiting a host snapshot or buffered changes.
    case loading
    /// Last operation succeeded.
    case ready
    /// Explicit failure; retained data is stale until recovery.
    case failed(SessionError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionLoadState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            let x = try SessionError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionLoadState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionLoadState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Mutations retain their original payload, attribution and deadline on retries.
indirect public enum SessionMutation: Hashable, Equatable {
    /// Allocate a runtime runner, bind its history item and register its directory.
    /// A directory-only `PutSession` commit cannot resolve this as `Created`.
    case create(SessionDraft)
    /// Route exact text using f20's attributed `SubmitInput` envelope.
    case submit(sessionId: String, text: String)
    /// Issue a session-only participation grant through coordination.
    case invite(sessionId: String, grantId: String, grantee: String, permissions: [SessionPermission], expiresAtMs: UInt64?)
    /// Revoke a participation grant without changing ownership or compute access.
    case revoke(sessionId: String, grantId: String, expectedRevision: UInt64)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .create(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .submit(let sessionId, let text):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: sessionId)
            try serializer.serialize_str(value: text)
        case .invite(let sessionId, let grantId, let grantee, let permissions, let expiresAtMs):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: sessionId)
            try serializer.serialize_str(value: grantId)
            try serializer.serialize_str(value: grantee)
            try serializeArray(value: permissions, serializer: serializer) { item, serializer in
                try item.serialize(serializer: serializer)
            }
            try serializeOption(value: expiresAtMs, serializer: serializer) { value, serializer in
                try serializer.serialize_u64(value: value)
            }
        case .revoke(let sessionId, let grantId, let expectedRevision):
            try serializer.serialize_variant_index(value: 3)
            try serializer.serialize_str(value: sessionId)
            try serializer.serialize_str(value: grantId)
            try serializer.serialize_u64(value: expectedRevision)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionMutation {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SessionDraft.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .create(x)
        case 1:
            let sessionId = try deserializer.deserialize_str()
            let text = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .submit(sessionId: sessionId, text: text)
        case 2:
            let sessionId = try deserializer.deserialize_str()
            let grantId = try deserializer.deserialize_str()
            let grantee = try deserializer.deserialize_str()
            let permissions = try deserializeArray(deserializer: deserializer) { deserializer in
                try SessionPermission.deserialize(deserializer: deserializer)
            }
            let expiresAtMs = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u64()
            }
            try deserializer.decrease_container_depth()
            return .invite(sessionId: sessionId, grantId: grantId, grantee: grantee, permissions: permissions, expiresAtMs: expiresAtMs)
        case 3:
            let sessionId = try deserializer.deserialize_str()
            let grantId = try deserializer.deserialize_str()
            let expectedRevision = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .revoke(sessionId: sessionId, grantId: grantId, expectedRevision: expectedRevision)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionMutation: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionMutation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Caller-allocated mutation identity, persisted by the host before dispatch.
public struct SessionMutationId: Hashable, Equatable {
    /// Unique across mutation kinds for this contributor/workspace.
    public var requestId: String
    /// Authority-clock deadline for first receipt, in Unix milliseconds.
    public var expiresAtMs: UInt64

    public init(requestId: String, expiresAtMs: UInt64) {
        self.requestId = requestId
        self.expiresAtMs = expiresAtMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.requestId)
        try serializer.serialize_u64(value: self.expiresAtMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionMutationId {
        try deserializer.increase_container_depth()
        let requestId = try deserializer.deserialize_str()
        let expiresAtMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return SessionMutationId(requestId: requestId, expiresAtMs: expiresAtMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionMutationId {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Mutation progress does not substitute for runtime input status.
indirect public enum SessionMutationState: Hashable, Equatable {
    /// Host work is in flight.
    case pending
    /// Coordination durably received input or committed metadata.
    case acknowledged(SessionAcknowledgement)
    /// Runtime allocation and directory registration completed.
    case created(SessionInfo)
    /// A direct runtime submission returned a fact; inspect the prompt's state.
    case runtimeReported
    /// Operation failed; the retry advice controls safe recovery.
    case failed(SessionError)
    /// Coordination no longer knows the result; execution may still have happened.
    case unknown

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .pending:
            try serializer.serialize_variant_index(value: 0)
        case .acknowledged(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .created(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .runtimeReported:
            try serializer.serialize_variant_index(value: 3)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .unknown:
            try serializer.serialize_variant_index(value: 5)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionMutationState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .pending
        case 1:
            let x = try SessionAcknowledgement.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .acknowledged(x)
        case 2:
            let x = try SessionInfo.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .created(x)
        case 3:
            try deserializer.decrease_container_depth()
            return .runtimeReported
        case 4:
            let x = try SessionError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        case 5:
            try deserializer.decrease_container_depth()
            return .unknown
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionMutationState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionMutationState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Reviewable creation, invitation, revocation or input operation.
public struct SessionMutationView: Hashable, Equatable {
    /// Immutable original attribution and retry identity.
    public var request: SessionRequest
    /// Exact original intent, retained for safe retries.
    public var mutation: SessionMutation
    /// Pending/error/acknowledgement feedback.
    public var state: SessionMutationState

    public init(request: SessionRequest, mutation: SessionMutation, state: SessionMutationState) {
        self.request = request
        self.mutation = mutation
        self.state = state
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.request.serialize(serializer: serializer)
        try self.mutation.serialize(serializer: serializer)
        try self.state.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionMutationView {
        try deserializer.increase_container_depth()
        let request = try SessionRequest.deserialize(deserializer: deserializer)
        let mutation = try SessionMutation.deserialize(deserializer: deserializer)
        let state = try SessionMutationState.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionMutationView(request: request, mutation: mutation, state: state)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionMutationView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host operation for one authenticated session context.
public struct SessionOperation: Hashable, Equatable {
    /// Exact provider, audience and logical chain binding.
    public var context: SessionContext
    /// Typed work to execute outside the reducer.
    public var action: SessionAction

    public init(context: SessionContext, action: SessionAction) {
        self.context = context
        self.action = action
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.action.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionOperation {
        try deserializer.increase_container_depth()
        let context = try SessionContext.deserialize(deserializer: deserializer)
        let action = try SessionAction.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionOperation(context: context, action: action)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionOperation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Session participation only; no variant grants file, process or model access.
indirect public enum SessionPermission: Hashable, Equatable {
    /// Read the authorized session.
    case observe
    /// Submit an attributed prompt.
    case submitInput
    /// Manage participation, subject to provider policy.
    case invite

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .observe:
            try serializer.serialize_variant_index(value: 0)
        case .submitInput:
            try serializer.serialize_variant_index(value: 1)
        case .invite:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionPermission {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .observe
        case 1:
            try deserializer.decrease_container_depth()
            return .submitInput
        case 2:
            try deserializer.decrease_container_depth()
            return .invite
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionPermission: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionPermission {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Attributed prompt, including local pending input and recovered remote facts.
public struct SessionPromptView: Hashable, Equatable {
    /// Stable session/contributor/request identity.
    public var input: SessionInputRef
    /// Actual contributor, never replaced with the owner.
    public var contributor: SessionContributor
    /// Exact locally submitted text; absent when f20 recovery has no text.
    public var text: String?
    /// Local dispatch feedback, absent for another client's submission.
    public var submission: SessionMutationState?
    /// Runtime-confirmed state only; absent even after backend receipt.
    public var runtime: SessionInputUpdate?

    public init(input: SessionInputRef, contributor: SessionContributor, text: String?, submission: SessionMutationState?, runtime: SessionInputUpdate?) {
        self.input = input
        self.contributor = contributor
        self.text = text
        self.submission = submission
        self.runtime = runtime
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.input.serialize(serializer: serializer)
        try self.contributor.serialize(serializer: serializer)
        try serializeOption(value: self.text, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.submission, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.runtime, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionPromptView {
        try deserializer.increase_container_depth()
        let input = try SessionInputRef.deserialize(deserializer: deserializer)
        let contributor = try SessionContributor.deserialize(deserializer: deserializer)
        let text = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let submission = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionMutationState.deserialize(deserializer: deserializer)
        }
        let runtime = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionInputUpdate.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return SessionPromptView(input: input, contributor: contributor, text: text, submission: submission, runtime: runtime)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionPromptView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Durable backend receipt; it contains no runtime order or execution status.
public struct SessionReceipt: Hashable, Equatable {
    /// Unchanged mutation identity.
    public var request: SessionRequestKey
    /// Original authority-clock receipt time.
    public var receivedAtMs: UInt64
    /// Inclusive minimum retention of the original result.
    public var retryUntilMs: UInt64

    public init(request: SessionRequestKey, receivedAtMs: UInt64, retryUntilMs: UInt64) {
        self.request = request
        self.receivedAtMs = receivedAtMs
        self.retryUntilMs = retryUntilMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.request.serialize(serializer: serializer)
        try serializer.serialize_u64(value: self.receivedAtMs)
        try serializer.serialize_u64(value: self.retryUntilMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionReceipt {
        try deserializer.increase_container_depth()
        let request = try SessionRequestKey.deserialize(deserializer: deserializer)
        let receivedAtMs = try deserializer.deserialize_u64()
        let retryUntilMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return SessionReceipt(request: request, receivedAtMs: receivedAtMs, retryUntilMs: retryUntilMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionReceipt {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Relationship to the signed-in contributor, separate from prompt authorship.
indirect public enum SessionRelationship: Hashable, Equatable {
    /// The current contributor owns this directory session.
    case owned
    /// The current contributor has an active participation grant.
    case invited

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .owned:
            try serializer.serialize_variant_index(value: 0)
        case .invited:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionRelationship {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .owned
        case 1:
            try deserializer.decrease_container_depth()
            return .invited
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionRelationship: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionRelationship {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Immutable attribution and retry context supplied to the host.
public struct SessionRequest: Hashable, Equatable {
    /// Workspace scope.
    public var workspaceId: String
    /// Identity returned by the authenticated snapshot adapter.
    public var contributor: SessionContributor
    /// Original retry ID and first-receipt deadline.
    public var mutation: SessionMutationId

    public init(workspaceId: String, contributor: SessionContributor, mutation: SessionMutationId) {
        self.workspaceId = workspaceId
        self.contributor = contributor
        self.mutation = mutation
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.workspaceId)
        try self.contributor.serialize(serializer: serializer)
        try self.mutation.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionRequest {
        try deserializer.increase_container_depth()
        let workspaceId = try deserializer.deserialize_str()
        let contributor = try SessionContributor.deserialize(deserializer: deserializer)
        let mutation = try SessionMutationId.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SessionRequest(workspaceId: workspaceId, contributor: contributor, mutation: mutation)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionRequest {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Stable retry lookup, distinct from a client-local effect continuation ID.
public struct SessionRequestKey: Hashable, Equatable {
    /// Workspace containing the mutation.
    public var workspaceId: String
    /// Original contributor, never the session owner by substitution.
    public var contributorId: String
    /// Original caller-generated mutation identity.
    public var requestId: String

    public init(workspaceId: String, contributorId: String, requestId: String) {
        self.workspaceId = workspaceId
        self.contributorId = contributorId
        self.requestId = requestId
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.workspaceId)
        try serializer.serialize_str(value: self.contributorId)
        try serializer.serialize_str(value: self.requestId)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionRequestKey {
        try deserializer.increase_container_depth()
        let workspaceId = try deserializer.deserialize_str()
        let contributorId = try deserializer.deserialize_str()
        let requestId = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return SessionRequestKey(workspaceId: workspaceId, contributorId: contributorId, requestId: requestId)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionRequestKey {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Named generated-shell result with the binary layout of [`SessionOutput`].
indirect public enum SessionResponse: Hashable, Equatable {
    /// Successful host result.
    case ok(SessionResult)
    /// Provider/runtime operation failure.
    case err(SessionError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SessionResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try SessionError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host results are admitted only through a matching pending continuation.
indirect public enum SessionResult: Hashable, Equatable {
    /// Consistent session directory and last retained runtime facts.
    case snapshot(SessionSnapshot)
    /// Relevant retained changes from the authenticated provider.
    case changes(SessionChanges)
    /// Cursor expired or audience/provider generation changed; fetch a snapshot.
    case snapshotRequired
    /// Runtime confirmed allocation and the host completed directory registration.
    /// This establishes neither prompt acceptance nor execution.
    case created(request: SessionRequestKey, session: SessionInfo)
    /// Backend receipt/commit without runtime success claims.
    case acknowledged(SessionAcknowledgement)
    /// Latest authenticated runtime input fact from an input-status query.
    case input(SessionInputUpdate)
    /// No retained coordination result; this does not authorize a new mutation.
    case unknown
    /// Provider confirmed that retrying the original immutable request is permitted.
    /// This never sends the mutation automatically.
    case retryable(SessionRequestKey)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .snapshot(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .changes(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .snapshotRequired:
            try serializer.serialize_variant_index(value: 2)
        case .created(let request, let session):
            try serializer.serialize_variant_index(value: 3)
            try request.serialize(serializer: serializer)
            try session.serialize(serializer: serializer)
        case .acknowledged(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .input(let x):
            try serializer.serialize_variant_index(value: 5)
            try x.serialize(serializer: serializer)
        case .unknown:
            try serializer.serialize_variant_index(value: 6)
        case .retryable(let x):
            try serializer.serialize_variant_index(value: 7)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SessionSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .snapshot(x)
        case 1:
            let x = try SessionChanges.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .changes(x)
        case 2:
            try deserializer.decrease_container_depth()
            return .snapshotRequired
        case 3:
            let request = try SessionRequestKey.deserialize(deserializer: deserializer)
            let session = try SessionInfo.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .created(request: request, session: session)
        case 4:
            let x = try SessionAcknowledgement.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .acknowledged(x)
        case 5:
            let x = try SessionInputUpdate.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .input(x)
        case 6:
            try deserializer.decrease_container_depth()
            return .unknown
        case 7:
            let x = try SessionRequestKey.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .retryable(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Retry advice preserved from f20; uncertain outcomes require lookup first.
indirect public enum SessionRetryAdvice: Hashable, Equatable {
    /// No automatic retry is permitted.
    case never
    /// Retry unchanged after the supplied authority-clock deadline.
    case sameRequest(notBeforeMs: UInt64?)
    /// Reconcile the original key before deciding what happened.
    case queryStatus

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .never:
            try serializer.serialize_variant_index(value: 0)
        case .sameRequest(let notBeforeMs):
            try serializer.serialize_variant_index(value: 1)
            try serializeOption(value: notBeforeMs, serializer: serializer) { value, serializer in
                try serializer.serialize_u64(value: value)
            }
        case .queryStatus:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionRetryAdvice {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .never
        case 1:
            let notBeforeMs = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_u64()
            }
            try deserializer.decrease_container_depth()
            return .sameRequest(notBeforeMs: notBeforeMs)
        case 2:
            try deserializer.decrease_container_depth()
            return .queryStatus
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SessionRetryAdvice: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionRetryAdvice {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authorized runtime route; relocation preserves the directory and logical item.
public struct SessionRuntimeBinding: Hashable, Equatable {
    /// Compute host executing this session; this is not a compute grant.
    public var hostId: String
    /// Runtime authenticated as the input-state producer.
    public var runtimeId: String

    public init(hostId: String, runtimeId: String) {
        self.hostId = hostId
        self.runtimeId = runtimeId
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.hostId)
        try serializer.serialize_str(value: self.runtimeId)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionRuntimeBinding {
        try deserializer.increase_container_depth()
        let hostId = try deserializer.deserialize_str()
        let runtimeId = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return SessionRuntimeBinding(hostId: hostId, runtimeId: runtimeId)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionRuntimeBinding {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Consistent session projection of an authorized f20 recovery snapshot.
public struct SessionSnapshot: Hashable, Equatable {
    /// Exact provider, audience and workspace binding of the request.
    public var context: SessionContext
    /// Durable boundary for subsequent buffered/retained updates.
    public var cursor: SessionCursor
    /// Verified submitting identity, resolved by the host connection.
    public var contributor: SessionContributor
    /// Available adapters, never inferred from directory registration.
    public var capabilities: SessionCapabilities
    /// Current active/revoked memberships needed to interpret participation.
    public var members: [MemberInfo]
    /// Authorized session metadata with explicit logical item bindings.
    public var sessions: [SessionInfo]
    /// Only session grants; compute/provider grants remain separate.
    public var grants: [SessionGrant]
    /// Last retained facts, authenticated by the provider when recorded, including
    /// prior runtimes after relocation. Missing prompt text remains unknown.
    public var inputs: [SessionInputUpdate]
    /// Latest bounded native output for each visible runner.
    public var transcripts: [SessionTranscript]
    /// Provider's Unix clock for grant and first-receipt deadlines.
    public var nowMs: UInt64

    public init(context: SessionContext, cursor: SessionCursor, contributor: SessionContributor, capabilities: SessionCapabilities, members: [MemberInfo], sessions: [SessionInfo], grants: [SessionGrant], inputs: [SessionInputUpdate], transcripts: [SessionTranscript], nowMs: UInt64) {
        self.context = context
        self.cursor = cursor
        self.contributor = contributor
        self.capabilities = capabilities
        self.members = members
        self.sessions = sessions
        self.grants = grants
        self.inputs = inputs
        self.transcripts = transcripts
        self.nowMs = nowMs
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.cursor.serialize(serializer: serializer)
        try self.contributor.serialize(serializer: serializer)
        try self.capabilities.serialize(serializer: serializer)
        try serializeArray(value: self.members, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.sessions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.grants, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.inputs, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.transcripts, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.nowMs)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionSnapshot {
        try deserializer.increase_container_depth()
        let context = try SessionContext.deserialize(deserializer: deserializer)
        let cursor = try SessionCursor.deserialize(deserializer: deserializer)
        let contributor = try SessionContributor.deserialize(deserializer: deserializer)
        let capabilities = try SessionCapabilities.deserialize(deserializer: deserializer)
        let members = try deserializeArray(deserializer: deserializer) { deserializer in
            try MemberInfo.deserialize(deserializer: deserializer)
        }
        let sessions = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionInfo.deserialize(deserializer: deserializer)
        }
        let grants = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionGrant.deserialize(deserializer: deserializer)
        }
        let inputs = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionInputUpdate.deserialize(deserializer: deserializer)
        }
        let transcripts = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionTranscript.deserialize(deserializer: deserializer)
        }
        let nowMs = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return SessionSnapshot(context: context, cursor: cursor, contributor: contributor, capabilities: capabilities, members: members, sessions: sessions, grants: grants, inputs: inputs, transcripts: transcripts, nowMs: nowMs)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Native runtime output, separate from immutable recorded history.
public struct SessionTranscript: Hashable, Equatable {
    /// Directory session that produced this output.
    public var sessionId: String
    /// Native turn identity.
    public var turnId: String
    /// Original prompt when the runtime has recorded the exact native turn mapping.
    public var input: SessionInputRef?
    /// Runtime's current native turn status.
    public var status: String
    /// Bounded display text from the runtime.
    public var text: String
    /// Full output remains available through the native runner history.
    public var truncated: Bool

    public init(sessionId: String, turnId: String, input: SessionInputRef?, status: String, text: String, truncated: Bool) {
        self.sessionId = sessionId
        self.turnId = turnId
        self.input = input
        self.status = status
        self.text = text
        self.truncated = truncated
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.sessionId)
        try serializer.serialize_str(value: self.turnId)
        try serializeOption(value: self.input, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_str(value: self.status)
        try serializer.serialize_str(value: self.text)
        try serializer.serialize_bool(value: self.truncated)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionTranscript {
        try deserializer.increase_container_depth()
        let sessionId = try deserializer.deserialize_str()
        let turnId = try deserializer.deserialize_str()
        let input = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionInputRef.deserialize(deserializer: deserializer)
        }
        let status = try deserializer.deserialize_str()
        let text = try deserializer.deserialize_str()
        let truncated = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return SessionTranscript(sessionId: sessionId, turnId: turnId, input: input, status: status, text: text, truncated: truncated)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionTranscript {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authorized visible session and its effective participation actions.
public struct SessionView: Hashable, Equatable {
    /// Directory and explicit runtime/history identities.
    public var session: SessionInfo
    /// Owned versus invited status for this client.
    public var relationship: SessionRelationship
    /// Currently available session actions; still authorized by the host on use.
    public var actions: [SessionPermission]
    /// Visible participation grants, including expired and revoked records.
    public var grants: [SessionGrant]

    public init(session: SessionInfo, relationship: SessionRelationship, actions: [SessionPermission], grants: [SessionGrant]) {
        self.session = session
        self.relationship = relationship
        self.actions = actions
        self.grants = grants
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.session.serialize(serializer: serializer)
        try self.relationship.serialize(serializer: serializer)
        try serializeArray(value: self.actions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.grants, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionView {
        try deserializer.increase_container_depth()
        let session = try SessionInfo.deserialize(deserializer: deserializer)
        let relationship = try SessionRelationship.deserialize(deserializer: deserializer)
        let actions = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionPermission.deserialize(deserializer: deserializer)
        }
        let grants = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionGrant.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return SessionView(session: session, relationship: relationship, actions: actions, grants: grants)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Portable session state for all client surfaces.
public struct SessionViewModel: Hashable, Equatable {
    /// Current provider, audience and chain.
    public var context: SessionContext?
    /// Snapshot progress and staleness.
    public var load: SessionLoadState
    /// Retained-change delivery status, separate from runtime execution.
    public var updates: SessionLoadState
    /// Host capabilities; unavailable until a connected adapter reports them.
    public var capabilities: SessionCapabilities
    /// Owned and actively invited sessions only.
    public var sessions: [SessionView]
    /// Selected coordination session, preserved through same-context recovery.
    public var selected: String?
    /// Exact logical session binding for history consumers, when selected.
    public var selectedHistory: SessionItemBinding?
    /// Attributed visible inputs. Vector position is not runtime delivery order.
    public var prompts: [SessionPromptView]
    /// Bounded native output for the visible sessions.
    public var transcripts: [SessionTranscript]
    /// Local pending, failed and acknowledged actions.
    public var mutations: [SessionMutationView]
    /// Client validation error without replacing a valid selection.
    public var actionError: SessionError?

    public init(context: SessionContext?, load: SessionLoadState, updates: SessionLoadState, capabilities: SessionCapabilities, sessions: [SessionView], selected: String?, selectedHistory: SessionItemBinding?, prompts: [SessionPromptView], transcripts: [SessionTranscript], mutations: [SessionMutationView], actionError: SessionError?) {
        self.context = context
        self.load = load
        self.updates = updates
        self.capabilities = capabilities
        self.sessions = sessions
        self.selected = selected
        self.selectedHistory = selectedHistory
        self.prompts = prompts
        self.transcripts = transcripts
        self.mutations = mutations
        self.actionError = actionError
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.context, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.load.serialize(serializer: serializer)
        try self.updates.serialize(serializer: serializer)
        try self.capabilities.serialize(serializer: serializer)
        try serializeArray(value: self.sessions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.selected, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.selectedHistory, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.prompts, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.transcripts, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.mutations, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.actionError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SessionViewModel {
        try deserializer.increase_container_depth()
        let context = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionContext.deserialize(deserializer: deserializer)
        }
        let load = try SessionLoadState.deserialize(deserializer: deserializer)
        let updates = try SessionLoadState.deserialize(deserializer: deserializer)
        let capabilities = try SessionCapabilities.deserialize(deserializer: deserializer)
        let sessions = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionView.deserialize(deserializer: deserializer)
        }
        let selected = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let selectedHistory = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionItemBinding.deserialize(deserializer: deserializer)
        }
        let prompts = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionPromptView.deserialize(deserializer: deserializer)
        }
        let transcripts = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionTranscript.deserialize(deserializer: deserializer)
        }
        let mutations = try deserializeArray(deserializer: deserializer) { deserializer in
            try SessionMutationView.deserialize(deserializer: deserializer)
        }
        let actionError = try deserializeOption(deserializer: deserializer) { deserializer in
            try SessionError.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return SessionViewModel(context: context, load: load, updates: updates, capabilities: capabilities, sessions: sessions, selected: selected, selectedHistory: selectedHistory, prompts: prompts, transcripts: transcripts, mutations: mutations, actionError: actionError)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SessionViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Full address of a single accepted stored representation.
public struct SourceRecord: Hashable, Equatable {
    /// Full 256-bit observation identity.
    public var observation: String
    /// Full logical item identity.
    public var item: String
    /// Full digest of the exact stored encoding.
    public var recordHash: String

    public init(observation: String, item: String, recordHash: String) {
        self.observation = observation
        self.item = item
        self.recordHash = recordHash
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.observation)
        try serializer.serialize_str(value: self.item)
        try serializer.serialize_str(value: self.recordHash)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SourceRecord {
        try deserializer.increase_container_depth()
        let observation = try deserializer.deserialize_str()
        let item = try deserializer.deserialize_str()
        let recordHash = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return SourceRecord(observation: observation, item: item, recordHash: recordHash)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SourceRecord {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Transport and timers remain host responsibilities; the core owns their order.
indirect public enum SubscriptionAction: Hashable, Equatable {
    /// Open authorized delivery and start buffering invalidations before returning.
    case join
    /// Await a buffered or future invalidation. Exactly one watch is pending.
    case watch(connection: String)
    /// Wait before another join; the core discards timers from retired contexts.
    case wait(delayMs: UInt32)
    /// Release only this connection and its queued notifications.
    case leave(connection: String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .join:
            try serializer.serialize_variant_index(value: 0)
        case .watch(let connection):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: connection)
        case .wait(let delayMs):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_u32(value: delayMs)
        case .leave(let connection):
            try serializer.serialize_variant_index(value: 3)
            try serializer.serialize_str(value: connection)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .join
        case 1:
            let connection = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .watch(connection: connection)
        case 2:
            let delayMs = try deserializer.deserialize_u32()
            try deserializer.decrease_container_depth()
            return .wait(delayMs: delayMs)
        case 3:
            let connection = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .leave(connection: connection)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SubscriptionAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Presentable subscription failure without credentials or transport secrets.
public struct SubscriptionError: Hashable, Equatable {
    /// Recovery behavior supplied by the responsible provider.
    public var kind: SubscriptionErrorKind
    /// User-visible explanation.
    public var message: String

    public init(kind: SubscriptionErrorKind, message: String) {
        self.kind = kind
        self.message = message
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.message)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionError {
        try deserializer.increase_container_depth()
        let kind = try SubscriptionErrorKind.deserialize(deserializer: deserializer)
        let message = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return SubscriptionError(kind: kind, message: message)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionError {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host failures distinguish retryable transport loss from unavailable access.
indirect public enum SubscriptionErrorKind: Hashable, Equatable {
    /// The host may retry after a bounded delay.
    case transport
    /// A provider or required host capability is not installed.
    case unavailable
    /// Current authorization no longer permits this context.
    case unauthorized

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .transport:
            try serializer.serialize_variant_index(value: 0)
        case .unavailable:
            try serializer.serialize_variant_index(value: 1)
        case .unauthorized:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionErrorKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .transport
        case 1:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 2:
            try deserializer.decrease_container_depth()
            return .unauthorized
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SubscriptionErrorKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionErrorKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client actions. Provider results cannot be forged through serialized events.
indirect public enum SubscriptionEvent: Hashable, Equatable {
    /// Join a provider/audience/chain context; changing any component retires old work.
    case connect(Context)
    /// Rejoin the current context and reconcile from a fresh snapshot.
    case reconnect
    /// Stop joining and release the connection.
    case disconnect

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .connect(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .reconnect:
            try serializer.serialize_variant_index(value: 1)
        case .disconnect:
            try serializer.serialize_variant_index(value: 2)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try Context.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .connect(x)
        case 1:
            try deserializer.decrease_container_depth()
            return .reconnect
        case 2:
            try deserializer.decrease_container_depth()
            return .disconnect
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SubscriptionEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host work for one explicit subscription context.
public struct SubscriptionOperation: Hashable, Equatable {
    /// Provider and audience authorized for this work.
    public var context: Context
    /// Requested platform work.
    public var action: SubscriptionAction

    public init(context: Context, action: SubscriptionAction) {
        self.context = context
        self.action = action
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.context.serialize(serializer: serializer)
        try self.action.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionOperation {
        try deserializer.increase_container_depth()
        let context = try Context.deserialize(deserializer: deserializer)
        let action = try SubscriptionAction.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return SubscriptionOperation(context: context, action: action)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionOperation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Generated shell response with the same binary layout as [`SubscriptionOutput`].
indirect public enum SubscriptionResponse: Hashable, Equatable {
    /// Successful host response.
    case ok(SubscriptionResult)
    /// Presentable failure.
    case err(SubscriptionError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try SubscriptionResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try SubscriptionError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SubscriptionResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Results are admitted only through the matching host continuation.
indirect public enum SubscriptionResult: Hashable, Equatable {
    /// Notification buffering is active; a replacement snapshot is now required.
    case joined(connection: String)
    /// Stored records, conflicts or content may have changed; reconcile the view.
    case changed
    /// The provider lost delivery continuity; rejoin and read a fresh snapshot.
    case closed
    /// Retry timer elapsed.
    case elapsed
    /// The host released the connection.
    case left

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .joined(let connection):
            try serializer.serialize_variant_index(value: 0)
            try serializer.serialize_str(value: connection)
        case .changed:
            try serializer.serialize_variant_index(value: 1)
        case .closed:
            try serializer.serialize_variant_index(value: 2)
        case .elapsed:
            try serializer.serialize_variant_index(value: 3)
        case .left:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let connection = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .joined(connection: connection)
        case 1:
            try deserializer.decrease_container_depth()
            return .changed
        case 2:
            try deserializer.decrease_container_depth()
            return .closed
        case 3:
            try deserializer.decrease_container_depth()
            return .elapsed
        case 4:
            try deserializer.decrease_container_depth()
            return .left
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for SubscriptionResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Client-visible connection and recovery state, independent of presentation.
public struct SubscriptionViewModel: Hashable, Equatable {
    /// Current provider, audience and chain.
    public var context: Context?
    /// A connection becomes live only after its replacement read succeeds.
    public var status: ConnectionStatus
    /// Last presentable failure, cleared by successful reconciliation.
    public var error: SubscriptionError?

    public init(context: Context?, status: ConnectionStatus, error: SubscriptionError?) {
        self.context = context
        self.status = status
        self.error = error
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.context, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.status.serialize(serializer: serializer)
        try serializeOption(value: self.error, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> SubscriptionViewModel {
        try deserializer.increase_container_depth()
        let context = try deserializeOption(deserializer: deserializer) { deserializer in
            try Context.deserialize(deserializer: deserializer)
        }
        let status = try ConnectionStatus.deserialize(deserializer: deserializer)
        let error = try deserializeOption(deserializer: deserializer) { deserializer in
            try SubscriptionError.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return SubscriptionViewModel(context: context, status: status, error: error)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> SubscriptionViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Timeline reads and resumable index construction.
indirect public enum TimelineAction: Hashable, Equatable {
    /// Query or begin constructing a complete snapshot.
    case window(view: TimelineView, position: TimelinePosition, limit: UInt32)
    /// Literal, case-insensitive search over indexed recorded text.
    case find(view: TimelineView, text: String, cursor: TimelineCursor?, limit: UInt32)
    /// Inspect a group's exact members through bounded pages.
    case members(revision: String, group: String, offset: UInt64, limit: UInt32)
    /// Advance one bounded indexing batch; clients can stop between batches.
    case advance(build: String)
    /// Retire a pending build while retaining the last complete snapshot.
    case cancel(build: String)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .window(let view, let position, let limit):
            try serializer.serialize_variant_index(value: 0)
            try view.serialize(serializer: serializer)
            try position.serialize(serializer: serializer)
            try serializer.serialize_u32(value: limit)
        case .find(let view, let text, let cursor, let limit):
            try serializer.serialize_variant_index(value: 1)
            try view.serialize(serializer: serializer)
            try serializer.serialize_str(value: text)
            try serializeOption(value: cursor, serializer: serializer) { value, serializer in
                try value.serialize(serializer: serializer)
            }
            try serializer.serialize_u32(value: limit)
        case .members(let revision, let group, let offset, let limit):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: revision)
            try serializer.serialize_str(value: group)
            try serializer.serialize_u64(value: offset)
            try serializer.serialize_u32(value: limit)
        case .advance(let build):
            try serializer.serialize_variant_index(value: 3)
            try serializer.serialize_str(value: build)
        case .cancel(let build):
            try serializer.serialize_variant_index(value: 4)
            try serializer.serialize_str(value: build)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineAction {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let view = try TimelineView.deserialize(deserializer: deserializer)
            let position = try TimelinePosition.deserialize(deserializer: deserializer)
            let limit = try deserializer.deserialize_u32()
            try deserializer.decrease_container_depth()
            return .window(view: view, position: position, limit: limit)
        case 1:
            let view = try TimelineView.deserialize(deserializer: deserializer)
            let text = try deserializer.deserialize_str()
            let cursor = try deserializeOption(deserializer: deserializer) { deserializer in
                try TimelineCursor.deserialize(deserializer: deserializer)
            }
            let limit = try deserializer.deserialize_u32()
            try deserializer.decrease_container_depth()
            return .find(view: view, text: text, cursor: cursor, limit: limit)
        case 2:
            let revision = try deserializer.deserialize_str()
            let group = try deserializer.deserialize_str()
            let offset = try deserializer.deserialize_u64()
            let limit = try deserializer.deserialize_u32()
            try deserializer.decrease_container_depth()
            return .members(revision: revision, group: group, offset: offset, limit: limit)
        case 3:
            let build = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .advance(build: build)
        case 4:
            let build = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .cancel(build: build)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineAction: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineAction {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// An exact record in an explicitly bound source.
public struct TimelineAddress: Hashable, Equatable {
    /// Current or retained namespace; never a filesystem path.
    public var source: TimelineSource
    /// Full operation ID and digest of its original stored encoding.
    public var record: RecordRef

    public init(source: TimelineSource, record: RecordRef) {
        self.source = source
        self.record = record
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.source.serialize(serializer: serializer)
        try self.record.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineAddress {
        try deserializer.increase_container_depth()
        let source = try TimelineSource.deserialize(deserializer: deserializer)
        let record = try RecordRef.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return TimelineAddress(source: source, record: record)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineAddress {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exact file change; native resolution checks every field against the commit.
public struct TimelineCommitFile: Hashable, Equatable {
    /// Full repository identity as decimal text.
    public var repository: String
    /// Complete commit hash.
    public var oid: String
    /// Current repository-relative path, or deleted path.
    public var path: String
    /// Previous path of a renamed or copied file.
    public var oldPath: String?
    /// First-parent blob, or absent for an addition.
    public var oldOid: String?
    /// Commit-side blob, or absent for a deletion.
    public var newOid: String?
    /// First-parent entry mode.
    public var oldMode: String?
    /// Commit-side entry mode.
    public var newMode: String?
    /// Git status letter: A, D, M, R, C, or T.
    public var status: String
    /// Either side cannot be represented faithfully as UTF-8 text.
    public var binary: Bool

    public init(repository: String, oid: String, path: String, oldPath: String?, oldOid: String?, newOid: String?, oldMode: String?, newMode: String?, status: String, binary: Bool) {
        self.repository = repository
        self.oid = oid
        self.path = path
        self.oldPath = oldPath
        self.oldOid = oldOid
        self.newOid = newOid
        self.oldMode = oldMode
        self.newMode = newMode
        self.status = status
        self.binary = binary
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.repository)
        try serializer.serialize_str(value: self.oid)
        try serializer.serialize_str(value: self.path)
        try serializeOption(value: self.oldPath, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.oldOid, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.newOid, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.oldMode, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.newMode, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_str(value: self.status)
        try serializer.serialize_bool(value: self.binary)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineCommitFile {
        try deserializer.increase_container_depth()
        let repository = try deserializer.deserialize_str()
        let oid = try deserializer.deserialize_str()
        let path = try deserializer.deserialize_str()
        let oldPath = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let oldOid = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let newOid = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let oldMode = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let newMode = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let status = try deserializer.deserialize_str()
        let binary = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return TimelineCommitFile(repository: repository, oid: oid, path: path, oldPath: oldPath, oldOid: oldOid, newOid: newOid, oldMode: oldMode, newMode: newMode, status: status, binary: binary)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineCommitFile {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exclusive position in one complete timeline revision and view.
public struct TimelineCursor: Hashable, Equatable {
    /// Opaque snapshot identity.
    public var revision: String
    /// Digest of filters and disclosure choices used for this cursor.
    public var view: String
    /// Absolute offset in that view, increasing toward older activities.
    public var offset: UInt64

    public init(revision: String, view: String, offset: UInt64) {
        self.revision = revision
        self.view = view
        self.offset = offset
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.revision)
        try serializer.serialize_str(value: self.view)
        try serializer.serialize_u64(value: self.offset)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineCursor {
        try deserializer.increase_container_depth()
        let revision = try deserializer.deserialize_str()
        let view = try deserializer.deserialize_str()
        let offset = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return TimelineCursor(revision: revision, view: view, offset: offset)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineCursor {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Attached details have their own disclosure, independent of a task group.
public struct TimelineDetails: Hashable, Equatable {
    /// Number of attached rows, when known without reading their content.
    public var count: UInt64?
    /// Effective item-detail disclosure in this view.
    public var expanded: Bool

    public init(count: UInt64?, expanded: Bool) {
        self.count = count
        self.expanded = expanded
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.count, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializer.serialize_bool(value: self.expanded)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineDetails {
        try deserializer.increase_container_depth()
        let count = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let expanded = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return TimelineDetails(count: count, expanded: expanded)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineDetails {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One explicit disclosure choice. Omitted groups use their recorded status.
public struct TimelineDisclosure: Hashable, Equatable {
    /// Stable group identity.
    public var group: String
    /// Whether its constituent activities are visible.
    public var expanded: Bool

    public init(group: String, expanded: Bool) {
        self.group = group
        self.expanded = expanded
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.group)
        try serializer.serialize_bool(value: self.expanded)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineDisclosure {
        try deserializer.increase_container_depth()
        let group = try deserializer.deserialize_str()
        let expanded = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return TimelineDisclosure(group: group, expanded: expanded)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineDisclosure {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Semantic Activity actions accepted from either composition.
indirect public enum TimelineEvent: Hashable, Equatable {
    /// Initialize this composition's bounded latest window.
    case load(TimelineSurface)
    /// Seek an exact occurrence without opening a native editor.
    case seek(surface: TimelineSurface, occurrence: String)
    /// Reveal the exact selection transferred from another composition.
    case reveal(surface: TimelineSurface, selection: TimelineSelection)
    /// Read the adjacent window in either direction.
    case page(surface: TimelineSurface, newer: Bool)
    /// Refresh while retaining the semantic viewport anchor.
    case refresh(TimelineSurface)
    /// Follow the newest activity and clear the new-activity indicator.
    case latest(TimelineSurface)
    /// Change recorded filters while retaining manual disclosure choices.
    case filter(surface: TimelineSurface, filter: Filter)
    /// Select or activate an exact row already supplied by the host.
    case select(surface: TimelineSurface, occurrence: String, `open`: Bool)
    /// Apply a single row-body click using the host-supplied row roles.
    case click(surface: TimelineSurface, occurrence: String)
    /// Select a row and open its full recorded JSON.
    case inspect(surface: TimelineSurface, occurrence: String)
    /// Toggle attached item details independently of the task disclosure.
    case details(surface: TimelineSurface, occurrence: String)
    /// Open an alternative recorded target for the current exact selection.
    case `open`(OpenTarget)
    /// Navigate without opening documents, including across page boundaries.
    case move(surface: TimelineSurface, delta: Int32)
    /// Toggle only a group's disclosure control.
    case toggle(surface: TimelineSurface, group: String)
    /// Search the native text index without replacing the graph with results.
    case find(surface: TimelineSurface, text: String)
    /// Move through global indexed Find matches.
    case match(surface: TimelineSurface, delta: Int32)
    /// Report only semantic visibility; pixel offsets stay in web-ui.
    case visible(surface: TimelineSurface, anchor: String?, groups: [String], atNewest: Bool)
    /// Cancel resumable native construction for this composition.
    case cancel(TimelineSurface)
    /// Retire transport work while keeping readable data and interaction state.
    case suspend

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .load(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .seek(let surface, let occurrence):
            try serializer.serialize_variant_index(value: 1)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: occurrence)
        case .reveal(let surface, let selection):
            try serializer.serialize_variant_index(value: 2)
            try surface.serialize(serializer: serializer)
            try selection.serialize(serializer: serializer)
        case .page(let surface, let newer):
            try serializer.serialize_variant_index(value: 3)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_bool(value: newer)
        case .refresh(let x):
            try serializer.serialize_variant_index(value: 4)
            try x.serialize(serializer: serializer)
        case .latest(let x):
            try serializer.serialize_variant_index(value: 5)
            try x.serialize(serializer: serializer)
        case .filter(let surface, let filter):
            try serializer.serialize_variant_index(value: 6)
            try surface.serialize(serializer: serializer)
            try filter.serialize(serializer: serializer)
        case .select(let surface, let occurrence, let `open`):
            try serializer.serialize_variant_index(value: 7)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: occurrence)
            try serializer.serialize_bool(value: `open`)
        case .click(let surface, let occurrence):
            try serializer.serialize_variant_index(value: 8)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: occurrence)
        case .inspect(let surface, let occurrence):
            try serializer.serialize_variant_index(value: 9)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: occurrence)
        case .details(let surface, let occurrence):
            try serializer.serialize_variant_index(value: 10)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: occurrence)
        case .`open`(let x):
            try serializer.serialize_variant_index(value: 11)
            try x.serialize(serializer: serializer)
        case .move(let surface, let delta):
            try serializer.serialize_variant_index(value: 12)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_i32(value: delta)
        case .toggle(let surface, let group):
            try serializer.serialize_variant_index(value: 13)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: group)
        case .find(let surface, let text):
            try serializer.serialize_variant_index(value: 14)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_str(value: text)
        case .match(let surface, let delta):
            try serializer.serialize_variant_index(value: 15)
            try surface.serialize(serializer: serializer)
            try serializer.serialize_i32(value: delta)
        case .visible(let surface, let anchor, let groups, let atNewest):
            try serializer.serialize_variant_index(value: 16)
            try surface.serialize(serializer: serializer)
            try serializeOption(value: anchor, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
            try serializeArray(value: groups, serializer: serializer) { item, serializer in
                try serializer.serialize_str(value: item)
            }
            try serializer.serialize_bool(value: atNewest)
        case .cancel(let x):
            try serializer.serialize_variant_index(value: 17)
            try x.serialize(serializer: serializer)
        case .suspend:
            try serializer.serialize_variant_index(value: 18)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try TimelineSurface.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .load(x)
        case 1:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let occurrence = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .seek(surface: surface, occurrence: occurrence)
        case 2:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let selection = try TimelineSelection.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .reveal(surface: surface, selection: selection)
        case 3:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let newer = try deserializer.deserialize_bool()
            try deserializer.decrease_container_depth()
            return .page(surface: surface, newer: newer)
        case 4:
            let x = try TimelineSurface.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .refresh(x)
        case 5:
            let x = try TimelineSurface.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .latest(x)
        case 6:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let filter = try Filter.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .filter(surface: surface, filter: filter)
        case 7:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let occurrence = try deserializer.deserialize_str()
            let `open` = try deserializer.deserialize_bool()
            try deserializer.decrease_container_depth()
            return .select(surface: surface, occurrence: occurrence, open: `open`)
        case 8:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let occurrence = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .click(surface: surface, occurrence: occurrence)
        case 9:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let occurrence = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .inspect(surface: surface, occurrence: occurrence)
        case 10:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let occurrence = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .details(surface: surface, occurrence: occurrence)
        case 11:
            let x = try OpenTarget.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .`open`(x)
        case 12:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let delta = try deserializer.deserialize_i32()
            try deserializer.decrease_container_depth()
            return .move(surface: surface, delta: delta)
        case 13:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let group = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .toggle(surface: surface, group: group)
        case 14:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let text = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .find(surface: surface, text: text)
        case 15:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let delta = try deserializer.deserialize_i32()
            try deserializer.decrease_container_depth()
            return .match(surface: surface, delta: delta)
        case 16:
            let surface = try TimelineSurface.deserialize(deserializer: deserializer)
            let anchor = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            let groups = try deserializeArray(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            let atNewest = try deserializer.deserialize_bool()
            try deserializer.decrease_container_depth()
            return .visible(surface: surface, anchor: anchor, groups: groups, atNewest: atNewest)
        case 17:
            let x = try TimelineSurface.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .cancel(x)
        case 18:
            try deserializer.decrease_container_depth()
            return .suspend
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared row coverage in lane units; pixels and SVG belong to the renderer.
public struct TimelineGeometry: Hashable, Equatable {
    /// Lane carrying this activity's node.
    public var lane: UInt32
    /// Occupied rails entering the upper row boundary.
    public var above: [UInt32]
    /// Occupied rails leaving the lower row boundary.
    public var below: [UInt32]
    /// Lane transitions at the node, drawn once per shared segment.
    public var transitions: [TimelineTransition]
    /// Muted subsets of the corresponding rails and transitions.
    public var mutedAbove: [UInt32]
    /// Muted lower rails.
    public var mutedBelow: [UInt32]
    /// Muted lane transitions.
    public var mutedTransitions: [TimelineTransition]
    /// Exact known parent occurrence identities.
    public var parents: [String]
    /// Whether filtered or folded rows lie immediately below this row.
    public var clippedBelow: Bool

    public init(lane: UInt32, above: [UInt32], below: [UInt32], transitions: [TimelineTransition], mutedAbove: [UInt32], mutedBelow: [UInt32], mutedTransitions: [TimelineTransition], parents: [String], clippedBelow: Bool) {
        self.lane = lane
        self.above = above
        self.below = below
        self.transitions = transitions
        self.mutedAbove = mutedAbove
        self.mutedBelow = mutedBelow
        self.mutedTransitions = mutedTransitions
        self.parents = parents
        self.clippedBelow = clippedBelow
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.lane)
        try serializeArray(value: self.above, serializer: serializer) { item, serializer in
            try serializer.serialize_u32(value: item)
        }
        try serializeArray(value: self.below, serializer: serializer) { item, serializer in
            try serializer.serialize_u32(value: item)
        }
        try serializeArray(value: self.transitions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.mutedAbove, serializer: serializer) { item, serializer in
            try serializer.serialize_u32(value: item)
        }
        try serializeArray(value: self.mutedBelow, serializer: serializer) { item, serializer in
            try serializer.serialize_u32(value: item)
        }
        try serializeArray(value: self.mutedTransitions, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.parents, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializer.serialize_bool(value: self.clippedBelow)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineGeometry {
        try deserializer.increase_container_depth()
        let lane = try deserializer.deserialize_u32()
        let above = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let below = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let transitions = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineTransition.deserialize(deserializer: deserializer)
        }
        let mutedAbove = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let mutedBelow = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u32()
        }
        let mutedTransitions = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineTransition.deserialize(deserializer: deserializer)
        }
        let parents = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let clippedBelow = try deserializer.deserialize_bool()
        try deserializer.decrease_container_depth()
        return TimelineGeometry(lane: lane, above: above, below: below, transitions: transitions, mutedAbove: mutedAbove, mutedBelow: mutedBelow, mutedTransitions: mutedTransitions, parents: parents, clippedBelow: clippedBelow)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineGeometry {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Safe connected task interval with explicit entry and exit attachments.
public struct TimelineGroup: Hashable, Equatable {
    /// Stable recorded task and path identity.
    public var id: String
    /// Total projected member activities, including the representative.
    public var count: UInt64
    /// Recorded task prompt or human work caption with its known status.
    public var summary: String
    /// Whether recorded execution is still live.
    public var live: Bool
    /// Whether this row is the group header.
    public var header: Bool
    /// Effective disclosure state in this view.
    public var expanded: Bool
    /// First activity in causal order.
    public var entry: String
    /// Last activity in causal order and native representative.
    public var exit: String

    public init(id: String, count: UInt64, summary: String, live: Bool, header: Bool, expanded: Bool, entry: String, exit: String) {
        self.id = id
        self.count = count
        self.summary = summary
        self.live = live
        self.header = header
        self.expanded = expanded
        self.entry = entry
        self.exit = exit
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_u64(value: self.count)
        try serializer.serialize_str(value: self.summary)
        try serializer.serialize_bool(value: self.live)
        try serializer.serialize_bool(value: self.header)
        try serializer.serialize_bool(value: self.expanded)
        try serializer.serialize_str(value: self.entry)
        try serializer.serialize_str(value: self.exit)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineGroup {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let count = try deserializer.deserialize_u64()
        let summary = try deserializer.deserialize_str()
        let live = try deserializer.deserialize_bool()
        let header = try deserializer.deserialize_bool()
        let expanded = try deserializer.deserialize_bool()
        let entry = try deserializer.deserialize_str()
        let exit = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return TimelineGroup(id: id, count: count, summary: summary, live: live, header: header, expanded: expanded, entry: entry, exit: exit)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineGroup {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One matching occurrence, which can be inside a folded group.
public struct TimelineMatch: Hashable, Equatable {
    /// Stable exact occurrence identity to seek.
    public var occurrence: String
    /// Containing group, if any.
    public var group: String?
    /// Exact native operation address.
    public var address: TimelineTarget
    /// Bounded matching recorded text.
    public var preview: String

    public init(occurrence: String, group: String?, address: TimelineTarget, preview: String) {
        self.occurrence = occurrence
        self.group = group
        self.address = address
        self.preview = preview
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.occurrence)
        try serializeOption(value: self.group, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.address.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.preview)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineMatch {
        try deserializer.increase_container_depth()
        let occurrence = try deserializer.deserialize_str()
        let group = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let address = try TimelineTarget.deserialize(deserializer: deserializer)
        let preview = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return TimelineMatch(occurrence: occurrence, group: group, address: address, preview: preview)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineMatch {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A bounded match page with an exact count from the searchable index.
public struct TimelineMatches: Hashable, Equatable {
    /// Snapshot identity shared by all hits.
    public var revision: String
    /// Matches in timeline order.
    public var matches: [TimelineMatch]
    /// Exact total matching activities.
    public var total: UInt64
    /// Continue at this match position.
    public var next: TimelineCursor?
    /// Activities whose complete recorded text is unavailable.
    public var unavailable: UInt64

    public init(revision: String, matches: [TimelineMatch], total: UInt64, next: TimelineCursor?, unavailable: UInt64) {
        self.revision = revision
        self.matches = matches
        self.total = total
        self.next = next
        self.unavailable = unavailable
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.revision)
        try serializeArray(value: self.matches, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.total)
        try serializeOption(value: self.next, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.unavailable)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineMatches {
        try deserializer.increase_container_depth()
        let revision = try deserializer.deserialize_str()
        let matches = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineMatch.deserialize(deserializer: deserializer)
        }
        let total = try deserializer.deserialize_u64()
        let next = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineCursor.deserialize(deserializer: deserializer)
        }
        let unavailable = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return TimelineMatches(revision: revision, matches: matches, total: total, next: next, unavailable: unavailable)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineMatches {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Starting point for a bounded window.
indirect public enum TimelinePosition: Hashable, Equatable {
    /// Newest projected activities.
    case latest
    /// Window containing this exact occurrence, opening its group if needed.
    case seek(String)
    /// Continue at a cursor returned by this view and snapshot.
    case page(TimelineCursor)
    /// Reconcile around an occurrence after accepting new recorded data.
    case refresh(String?)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .latest:
            try serializer.serialize_variant_index(value: 0)
        case .seek(let x):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: x)
        case .page(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .refresh(let x):
            try serializer.serialize_variant_index(value: 3)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelinePosition {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .latest
        case 1:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .seek(x)
        case 2:
            let x = try TimelineCursor.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .page(x)
        case 3:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .refresh(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelinePosition: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelinePosition {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Compact row presentation; source content and exact destinations stay separate.
public struct TimelinePresentation: Hashable, Equatable {
    /// Activity classification, including human versus agent conversation.
    public var label: String
    /// Optional content heading such as the recorded tool name.
    public var title: String
    /// Session caption at an actual graph endpoint.
    public var sessionLabel: String
    /// The physical anchor currently displays its folded task summary.
    public var taskSummary: Bool
    /// Whether the row represents an individually actionable file.
    public var file: Bool
    /// Recorded path used to display an actionable file's name and directory.
    public var filePath: String?
    /// Physical parent of an inline detail; details never own a graph node.
    public var parent: String?

    public init(label: String, title: String, sessionLabel: String, taskSummary: Bool, file: Bool, filePath: String?, parent: String?) {
        self.label = label
        self.title = title
        self.sessionLabel = sessionLabel
        self.taskSummary = taskSummary
        self.file = file
        self.filePath = filePath
        self.parent = parent
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.label)
        try serializer.serialize_str(value: self.title)
        try serializer.serialize_str(value: self.sessionLabel)
        try serializer.serialize_bool(value: self.taskSummary)
        try serializer.serialize_bool(value: self.file)
        try serializeOption(value: self.filePath, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.parent, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelinePresentation {
        try deserializer.increase_container_depth()
        let label = try deserializer.deserialize_str()
        let title = try deserializer.deserialize_str()
        let sessionLabel = try deserializer.deserialize_str()
        let taskSummary = try deserializer.deserialize_bool()
        let file = try deserializer.deserialize_bool()
        let filePath = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let parent = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return TimelinePresentation(label: label, title: title, sessionLabel: sessionLabel, taskSummary: taskSummary, file: file, filePath: filePath, parent: parent)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelinePresentation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Progress reported between cancellable native indexing batches.
public struct TimelineProgress: Hashable, Equatable {
    /// Opaque resumable build identity.
    public var build: String
    /// Human-readable stage, without implementation paths.
    public var stage: String
    /// Records processed in this stage.
    public var processed: UInt64
    /// Known stage total, when available.
    public var total: UInt64?
    /// Last complete snapshot remains available until this build is published.
    public var previousRevision: String?

    public init(build: String, stage: String, processed: UInt64, total: UInt64?, previousRevision: String?) {
        self.build = build
        self.stage = stage
        self.processed = processed
        self.total = total
        self.previousRevision = previousRevision
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.build)
        try serializer.serialize_str(value: self.stage)
        try serializer.serialize_u64(value: self.processed)
        try serializeOption(value: self.total, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeOption(value: self.previousRevision, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineProgress {
        try deserializer.increase_container_depth()
        let build = try deserializer.deserialize_str()
        let stage = try deserializer.deserialize_str()
        let processed = try deserializer.deserialize_u64()
        let total = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let previousRevision = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return TimelineProgress(build: build, stage: stage, processed: processed, total: total, previousRevision: previousRevision)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineProgress {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One semantic attachment, resolved without time or label guesses.
public struct TimelineRelationship: Hashable, Equatable {
    /// Type of the recorded attachment.
    public var kind: TimelineRelationshipKind
    /// Older endpoint occurrence, when established.
    public var parent: String?
    /// Exact record or Git object supplying the relationship.
    public var source: TimelineTarget
    /// Explicit reason an endpoint could not be established.
    public var unresolved: String?

    public init(kind: TimelineRelationshipKind, parent: String?, source: TimelineTarget, unresolved: String?) {
        self.kind = kind
        self.parent = parent
        self.source = source
        self.unresolved = unresolved
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try serializeOption(value: self.parent, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.source.serialize(serializer: serializer)
        try serializeOption(value: self.unresolved, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineRelationship {
        try deserializer.increase_container_depth()
        let kind = try TimelineRelationshipKind.deserialize(deserializer: deserializer)
        let parent = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let source = try TimelineTarget.deserialize(deserializer: deserializer)
        let unresolved = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return TimelineRelationship(kind: kind, parent: parent, source: source, unresolved: unresolved)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineRelationship {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Relationship semantics are separate from immutable physical parent records.
indirect public enum TimelineRelationshipKind: Hashable, Equatable {
    /// Recorded causal continuation.
    case parent
    /// Exact activation to a child execution's first activity.
    case spawn
    /// Child execution terminal to its parent's completion activity.
    case completion
    /// Explicit fork boundary.
    case fork
    /// Repository-qualified commit or recorded commit parent.
    case git

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .parent:
            try serializer.serialize_variant_index(value: 0)
        case .spawn:
            try serializer.serialize_variant_index(value: 1)
        case .completion:
            try serializer.serialize_variant_index(value: 2)
        case .fork:
            try serializer.serialize_variant_index(value: 3)
        case .git:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineRelationshipKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .parent
        case 1:
            try deserializer.decrease_container_depth()
            return .spawn
        case 2:
            try deserializer.decrease_container_depth()
            return .completion
        case 3:
            try deserializer.decrease_container_depth()
            return .fork
        case 4:
            try deserializer.decrease_container_depth()
            return .git
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineRelationshipKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineRelationshipKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One bounded query against a versioned Activity index.
public struct TimelineRequest: Hashable, Equatable {
    /// Explicit supported wire version.
    public var version: UInt32
    /// Query within the bound repository and chain.
    public var action: TimelineAction

    public init(version: UInt32, action: TimelineAction) {
        self.version = version
        self.action = action
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.version)
        try self.action.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineRequest {
        try deserializer.increase_container_depth()
        let version = try deserializer.deserialize_u32()
        let action = try TimelineAction.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return TimelineRequest(version: version, action: action)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineRequest {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A supported timeline response; progress never masquerades as latest history.
indirect public enum TimelineResponse: Hashable, Equatable {
    /// Complete revision with a bounded visible window.
    case window(TimelineWindow)
    /// Indexed matches, each anchored to its actual occurrence.
    case found(TimelineMatches)
    /// Progress toward a complete replacement revision.
    case building(TimelineProgress)
    /// The requested build was cancelled.
    case cancelled
    /// The requested cursor expired; seek the retained occurrence again.
    case stale

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .window(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .found(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .building(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        case .cancelled:
            try serializer.serialize_variant_index(value: 3)
        case .stale:
            try serializer.serialize_variant_index(value: 4)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try TimelineWindow.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .window(x)
        case 1:
            let x = try TimelineMatches.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .found(x)
        case 2:
            let x = try TimelineProgress.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .building(x)
        case 3:
            try deserializer.decrease_container_depth()
            return .cancelled
        case 4:
            try deserializer.decrease_container_depth()
            return .stale
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// A displayed occurrence or a safe connected group.
public struct TimelineRow: Hashable, Equatable {
    /// Stable occurrence identity, independent of the logical item.
    public var occurrence: String
    /// Logical item updated by this occurrence.
    public var item: String
    /// Exact recorded operation or live Git commit for native activation.
    public var address: TimelineTarget
    /// Constituent exact records, including linked raw inputs and folded members.
    public var records: [TimelineAddress]
    /// Recorded category.
    public var kind: ActivityKind
    /// Concise activity label.
    public var title: String
    /// Bounded recorded preview or file path.
    public var preview: String
    /// Recorded actor label, or its complete identity when unnamed.
    public var author: String
    /// Recorded session label, when known.
    public var session: String
    /// Concise recorded classifications.
    public var tags: [String]
    /// Unmodified recorded Unix time in milliseconds, when supplied.
    public var timestamp: UInt64?
    /// Native activation for this occurrence.
    public var `open`: OpenTarget
    /// Why activation falls back to operation JSON, when applicable.
    public var unavailable: String?
    /// Display roles resolved from the recorded operation.
    public var presentation: TimelinePresentation
    /// Independent disclosure of attached record or file rows.
    public var details: TimelineDetails?
    /// Group summary or membership.
    public var group: TimelineGroup?
    /// Exact semantic attachments; unresolved targets remain explicit.
    public var relationships: [TimelineRelationship]
    /// Coalesced coverage, including rails with both endpoints outside a window.
    public var graph: TimelineGeometry

    public init(occurrence: String, item: String, address: TimelineTarget, records: [TimelineAddress], kind: ActivityKind, title: String, preview: String, author: String, session: String, tags: [String], timestamp: UInt64?, `open`: OpenTarget, unavailable: String?, presentation: TimelinePresentation, details: TimelineDetails?, group: TimelineGroup?, relationships: [TimelineRelationship], graph: TimelineGeometry) {
        self.occurrence = occurrence
        self.item = item
        self.address = address
        self.records = records
        self.kind = kind
        self.title = title
        self.preview = preview
        self.author = author
        self.session = session
        self.tags = tags
        self.timestamp = timestamp
        self.`open` = `open`
        self.unavailable = unavailable
        self.presentation = presentation
        self.details = details
        self.group = group
        self.relationships = relationships
        self.graph = graph
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.occurrence)
        try serializer.serialize_str(value: self.item)
        try self.address.serialize(serializer: serializer)
        try serializeArray(value: self.records, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.kind.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.title)
        try serializer.serialize_str(value: self.preview)
        try serializer.serialize_str(value: self.author)
        try serializer.serialize_str(value: self.session)
        try serializeArray(value: self.tags, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeOption(value: self.timestamp, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try self.`open`.serialize(serializer: serializer)
        try serializeOption(value: self.unavailable, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try self.presentation.serialize(serializer: serializer)
        try serializeOption(value: self.details, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.group, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.relationships, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.graph.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineRow {
        try deserializer.increase_container_depth()
        let occurrence = try deserializer.deserialize_str()
        let item = try deserializer.deserialize_str()
        let address = try TimelineTarget.deserialize(deserializer: deserializer)
        let records = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineAddress.deserialize(deserializer: deserializer)
        }
        let kind = try ActivityKind.deserialize(deserializer: deserializer)
        let title = try deserializer.deserialize_str()
        let preview = try deserializer.deserialize_str()
        let author = try deserializer.deserialize_str()
        let session = try deserializer.deserialize_str()
        let tags = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let timestamp = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let `open` = try OpenTarget.deserialize(deserializer: deserializer)
        let unavailable = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let presentation = try TimelinePresentation.deserialize(deserializer: deserializer)
        let details = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineDetails.deserialize(deserializer: deserializer)
        }
        let group = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineGroup.deserialize(deserializer: deserializer)
        }
        let relationships = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineRelationship.deserialize(deserializer: deserializer)
        }
        let graph = try TimelineGeometry.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return TimelineRow(occurrence: occurrence, item: item, address: address, records: records, kind: kind, title: title, preview: preview, author: author, session: session, tags: tags, timestamp: timestamp, open: `open`, unavailable: unavailable, presentation: presentation, details: details, group: group, relationships: relationships, graph: graph)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineRow {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// In-place Find state and globally indexed match position.
public struct TimelineSearch: Hashable, Equatable {
    /// Submitted literal text.
    public var text: String
    /// Read status, preserving readable timeline rows on failure.
    public var state: RequestState
    /// Current bounded match page.
    public var matches: [TimelineMatch]
    /// Exact global match count.
    public var total: UInt64
    /// First match position in the loaded page.
    public var offset: UInt64
    /// Current global match position.
    public var current: UInt64?
    /// Host cursor used for indexed navigation between match pages.
    public var next: TimelineCursor?
    /// Records whose complete searchable text is unavailable.
    public var unavailable: UInt64

    public init(text: String, state: RequestState, matches: [TimelineMatch], total: UInt64, offset: UInt64, current: UInt64?, next: TimelineCursor?, unavailable: UInt64) {
        self.text = text
        self.state = state
        self.matches = matches
        self.total = total
        self.offset = offset
        self.current = current
        self.next = next
        self.unavailable = unavailable
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.text)
        try self.state.serialize(serializer: serializer)
        try serializeArray(value: self.matches, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.total)
        try serializer.serialize_u64(value: self.offset)
        try serializeOption(value: self.current, serializer: serializer) { value, serializer in
            try serializer.serialize_u64(value: value)
        }
        try serializeOption(value: self.next, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.unavailable)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineSearch {
        try deserializer.increase_container_depth()
        let text = try deserializer.deserialize_str()
        let state = try RequestState.deserialize(deserializer: deserializer)
        let matches = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineMatch.deserialize(deserializer: deserializer)
        }
        let total = try deserializer.deserialize_u64()
        let offset = try deserializer.deserialize_u64()
        let current = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_u64()
        }
        let next = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineCursor.deserialize(deserializer: deserializer)
        }
        let unavailable = try deserializer.deserialize_u64()
        try deserializer.decrease_container_depth()
        return TimelineSearch(text: text, state: state, matches: matches, total: total, offset: offset, current: current, next: next, unavailable: unavailable)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineSearch {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Exact selected occurrence and its native destination.
public struct TimelineSelection: Hashable, Equatable {
    /// Stable activity occurrence.
    public var occurrence: String
    /// Exact stored record or repository-qualified Git commit.
    public var address: TimelineTarget

    public init(occurrence: String, address: TimelineTarget) {
        self.occurrence = occurrence
        self.address = address
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.occurrence)
        try self.address.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineSelection {
        try deserializer.increase_container_depth()
        let occurrence = try deserializer.deserialize_str()
        let address = try TimelineTarget.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return TimelineSelection(occurrence: occurrence, address: address)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineSelection {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Physical namespace installed by the native host.
indirect public enum TimelineSource: Hashable, Equatable {
    /// Accepted current records and their recorded migration mappings.
    case current
    /// Explicitly bound retained records or a migration archive.
    case retained

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .current:
            try serializer.serialize_variant_index(value: 0)
        case .retained:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineSource {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .current
        case 1:
            try deserializer.decrease_container_depth()
            return .retained
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineSource: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineSource {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Independent history composition sharing exact selection and native actions.
indirect public enum TimelineSurface: Hashable, Equatable {
    /// Full Activity editor.
    case editor
    /// Compact sidebar.
    case mini

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .editor:
            try serializer.serialize_variant_index(value: 0)
        case .mini:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineSurface {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .editor
        case 1:
            try deserializer.decrease_container_depth()
            return .mini
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineSurface: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineSurface {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One composition's cached rows and semantic interaction state.
public struct TimelineSurfaceView: Hashable, Equatable {
    /// Last readable window; failures never replace this with an empty table.
    public var window: TimelineWindow?
    /// Window read status.
    public var state: RequestState
    /// Current source filters.
    public var filter: Filter
    /// Independent Find state.
    public var search: TimelineSearch
    /// Cancellable native index progress.
    public var progress: TimelineProgress?
    /// Exact semantic destination to reveal after navigation or Find.
    public var focus: String?
    /// Changes for every explicit viewport destination, including a repeated seek.
    public var focusRevision: UInt64
    /// New activities arrived while reading an older position.
    public var newActivity: Bool
    /// Serialized bytes currently retained for this composition's timeline.
    public var cachedBytes: UInt64
    /// Controls awaiting the latest authoritative disclosure window.
    public var pendingDisclosures: [String]

    public init(window: TimelineWindow?, state: RequestState, filter: Filter, search: TimelineSearch, progress: TimelineProgress?, focus: String?, focusRevision: UInt64, newActivity: Bool, cachedBytes: UInt64, pendingDisclosures: [String]) {
        self.window = window
        self.state = state
        self.filter = filter
        self.search = search
        self.progress = progress
        self.focus = focus
        self.focusRevision = focusRevision
        self.newActivity = newActivity
        self.cachedBytes = cachedBytes
        self.pendingDisclosures = pendingDisclosures
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeOption(value: self.window, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.state.serialize(serializer: serializer)
        try self.filter.serialize(serializer: serializer)
        try self.search.serialize(serializer: serializer)
        try serializeOption(value: self.progress, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.focus, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.serialize_u64(value: self.focusRevision)
        try serializer.serialize_bool(value: self.newActivity)
        try serializer.serialize_u64(value: self.cachedBytes)
        try serializeArray(value: self.pendingDisclosures, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineSurfaceView {
        try deserializer.increase_container_depth()
        let window = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineWindow.deserialize(deserializer: deserializer)
        }
        let state = try RequestState.deserialize(deserializer: deserializer)
        let filter = try Filter.deserialize(deserializer: deserializer)
        let search = try TimelineSearch.deserialize(deserializer: deserializer)
        let progress = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineProgress.deserialize(deserializer: deserializer)
        }
        let focus = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let focusRevision = try deserializer.deserialize_u64()
        let newActivity = try deserializer.deserialize_bool()
        let cachedBytes = try deserializer.deserialize_u64()
        let pendingDisclosures = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return TimelineSurfaceView(window: window, state: state, filter: filter, search: search, progress: progress, focus: focus, focusRevision: focusRevision, newActivity: newActivity, cachedBytes: cachedBytes, pendingDisclosures: pendingDisclosures)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineSurfaceView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// An exact native destination, without assigning operation IDs to Git objects.
indirect public enum TimelineTarget: Hashable, Equatable {
    /// Accepted current or retained operation bytes.
    case record(TimelineAddress)
    /// Immutable commit in the host's explicitly bound repository.
    case commit(repository: String, oid: String)
    /// Exact first-parent file change in a repository-qualified commit.
    case commitFile(TimelineCommitFile)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .record(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .commit(let repository, let oid):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: repository)
            try serializer.serialize_str(value: oid)
        case .commitFile(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineTarget {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try TimelineAddress.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .record(x)
        case 1:
            let repository = try deserializer.deserialize_str()
            let oid = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .commit(repository: repository, oid: oid)
        case 2:
            let x = try TimelineCommitFile.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .commitFile(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for TimelineTarget: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineTarget {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// One shared transition between two lane columns.
public struct TimelineTransition: Hashable, Equatable {
    public var field0: UInt32
    public var field1: UInt32

    public init(field0: UInt32, field1: UInt32) {
        self.field0 = field0
        self.field1 = field1
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.field0)
        try serializer.serialize_u32(value: self.field1)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineTransition {
        try deserializer.increase_container_depth()
        let field0 = try deserializer.deserialize_u32()
        let field1 = try deserializer.deserialize_u32()
        try deserializer.decrease_container_depth()
        return TimelineTransition(field0: field0, field1: field1)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineTransition {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Scope and disclosure state applied before paging.
public struct TimelineView: Hashable, Equatable {
    /// Recorded kinds, author, recorder, session, or path.
    public var filter: Filter
    /// Manual or temporary choices, independent for each client composition.
    public var disclosures: [TimelineDisclosure]
    /// Physical activities whose attached record or file rows are open.
    public var details: [String]
    /// Individually revealed activities, including matches inside folded tasks.
    public var exposed: [String]

    public init(filter: Filter, disclosures: [TimelineDisclosure], details: [String], exposed: [String]) {
        self.filter = filter
        self.disclosures = disclosures
        self.details = details
        self.exposed = exposed
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.filter.serialize(serializer: serializer)
        try serializeArray(value: self.disclosures, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.details, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.exposed, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineView {
        try deserializer.increase_container_depth()
        let filter = try Filter.deserialize(deserializer: deserializer)
        let disclosures = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineDisclosure.deserialize(deserializer: deserializer)
        }
        let details = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let exposed = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return TimelineView(filter: filter, disclosures: disclosures, details: details, exposed: exposed)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineView {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared timeline selection with independent editor and mini windows.
public struct TimelineViewModel: Hashable, Equatable {
    /// Full editor state.
    public var editor: TimelineSurfaceView
    /// Compact sidebar state.
    public var mini: TimelineSurfaceView
    /// Exact selection shared by the two compositions.
    public var selected: TimelineSelection?
    /// Latest native activation status.
    public var `open`: RequestState
    /// Explanation for a native JSON fallback or unavailable action.
    public var notice: String?

    public init(editor: TimelineSurfaceView, mini: TimelineSurfaceView, selected: TimelineSelection?, `open`: RequestState, notice: String?) {
        self.editor = editor
        self.mini = mini
        self.selected = selected
        self.`open` = `open`
        self.notice = notice
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.editor.serialize(serializer: serializer)
        try self.mini.serialize(serializer: serializer)
        try serializeOption(value: self.selected, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.`open`.serialize(serializer: serializer)
        try serializeOption(value: self.notice, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineViewModel {
        try deserializer.increase_container_depth()
        let editor = try TimelineSurfaceView.deserialize(deserializer: deserializer)
        let mini = try TimelineSurfaceView.deserialize(deserializer: deserializer)
        let selected = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineSelection.deserialize(deserializer: deserializer)
        }
        let `open` = try RequestState.deserialize(deserializer: deserializer)
        let notice = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return TimelineViewModel(editor: editor, mini: mini, selected: selected, open: `open`, notice: notice)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Rows, grouping and graph coverage from one atomically published revision.
public struct TimelineWindow: Hashable, Equatable {
    /// Supported timeline wire version.
    public var version: UInt32
    /// Opaque revision shared by every row and route.
    public var revision: String
    /// Ordered rows, newest first.
    public var rows: [TimelineRow]
    /// Window before this one, toward newer activities.
    public var newer: TimelineCursor?
    /// Window after this one, toward older activities.
    public var older: TimelineCursor?
    /// Offset of the first returned row in the requested view.
    public var offset: UInt64
    /// Exact projected activity count in this scope before folding.
    public var activities: UInt64
    /// Number of visible rows with these disclosure choices.
    public var visibleRows: UInt64
    /// Highest occupied abstract lane, stable across windows in this revision.
    public var maxLane: UInt32
    /// Recorded data that prevents a complete relationship or content result.
    public var gaps: [String]
    /// Replacement build, if the previous complete snapshot is being served.
    public var rebuilding: TimelineProgress?

    public init(version: UInt32, revision: String, rows: [TimelineRow], newer: TimelineCursor?, older: TimelineCursor?, offset: UInt64, activities: UInt64, visibleRows: UInt64, maxLane: UInt32, gaps: [String], rebuilding: TimelineProgress?) {
        self.version = version
        self.revision = revision
        self.rows = rows
        self.newer = newer
        self.older = older
        self.offset = offset
        self.activities = activities
        self.visibleRows = visibleRows
        self.maxLane = maxLane
        self.gaps = gaps
        self.rebuilding = rebuilding
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.version)
        try serializer.serialize_str(value: self.revision)
        try serializeArray(value: self.rows, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeOption(value: self.newer, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeOption(value: self.older, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.serialize_u64(value: self.offset)
        try serializer.serialize_u64(value: self.activities)
        try serializer.serialize_u64(value: self.visibleRows)
        try serializer.serialize_u32(value: self.maxLane)
        try serializeArray(value: self.gaps, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeOption(value: self.rebuilding, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> TimelineWindow {
        try deserializer.increase_container_depth()
        let version = try deserializer.deserialize_u32()
        let revision = try deserializer.deserialize_str()
        let rows = try deserializeArray(deserializer: deserializer) { deserializer in
            try TimelineRow.deserialize(deserializer: deserializer)
        }
        let newer = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineCursor.deserialize(deserializer: deserializer)
        }
        let older = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineCursor.deserialize(deserializer: deserializer)
        }
        let offset = try deserializer.deserialize_u64()
        let activities = try deserializer.deserialize_u64()
        let visibleRows = try deserializer.deserialize_u64()
        let maxLane = try deserializer.deserialize_u32()
        let gaps = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let rebuilding = try deserializeOption(deserializer: deserializer) { deserializer in
            try TimelineProgress.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return TimelineWindow(version: version, revision: revision, rows: rows, newer: newer, older: older, offset: offset, activities: activities, visibleRows: visibleRows, maxLane: maxLane, gaps: gaps, rebuilding: rebuilding)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> TimelineWindow {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// The typed presentation state shared by all client surfaces.
public struct ViewModel: Hashable, Equatable {
    /// Whether the client has processed its start event (not host readiness).
    public var initialized: Bool
    /// Loading, error or host information from the bootstrap reducer.
    public var bootstrap: LoadState
    /// Shared history interaction, stored records and field content.
    public var history: HistoryViewModel
    /// Shared workspace/repository navigation, members and peer activity.
    public var workspace: WorkspaceViewModel
    /// Shared connection status and reconciliation readiness.
    public var subscriptions: SubscriptionViewModel
    /// Session selection, pending mutations and runtime-confirmed input facts.
    public var sessions: SessionViewModel
    /// Activity, task, error, triage and need-input views with source references.
    public var projections: ProjectionViewModel
    /// Resource availability, allowed model actions, progress and controller status.
    public var resources: ResourceViewModel
    /// Versioned settings and rules, pending drafts and provider save feedback.
    public var configuration: ConfigurationViewModel
    /// Git/GitHub data and recorded-session selection, without live runtime claims.
    public var repository: RepositoryViewModel

    public init(initialized: Bool, bootstrap: LoadState, history: HistoryViewModel, workspace: WorkspaceViewModel, subscriptions: SubscriptionViewModel, sessions: SessionViewModel, projections: ProjectionViewModel, resources: ResourceViewModel, configuration: ConfigurationViewModel, repository: RepositoryViewModel) {
        self.initialized = initialized
        self.bootstrap = bootstrap
        self.history = history
        self.workspace = workspace
        self.subscriptions = subscriptions
        self.sessions = sessions
        self.projections = projections
        self.resources = resources
        self.configuration = configuration
        self.repository = repository
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_bool(value: self.initialized)
        try self.bootstrap.serialize(serializer: serializer)
        try self.history.serialize(serializer: serializer)
        try self.workspace.serialize(serializer: serializer)
        try self.subscriptions.serialize(serializer: serializer)
        try self.sessions.serialize(serializer: serializer)
        try self.projections.serialize(serializer: serializer)
        try self.resources.serialize(serializer: serializer)
        try self.configuration.serialize(serializer: serializer)
        try self.repository.serialize(serializer: serializer)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> ViewModel {
        try deserializer.increase_container_depth()
        let initialized = try deserializer.deserialize_bool()
        let bootstrap = try LoadState.deserialize(deserializer: deserializer)
        let history = try HistoryViewModel.deserialize(deserializer: deserializer)
        let workspace = try WorkspaceViewModel.deserialize(deserializer: deserializer)
        let subscriptions = try SubscriptionViewModel.deserialize(deserializer: deserializer)
        let sessions = try SessionViewModel.deserialize(deserializer: deserializer)
        let projections = try ProjectionViewModel.deserialize(deserializer: deserializer)
        let resources = try ResourceViewModel.deserialize(deserializer: deserializer)
        let configuration = try ConfigurationViewModel.deserialize(deserializer: deserializer)
        let repository = try RepositoryViewModel.deserialize(deserializer: deserializer)
        try deserializer.decrease_container_depth()
        return ViewModel(initialized: initialized, bootstrap: bootstrap, history: history, workspace: workspace, subscriptions: subscriptions, sessions: sessions, projections: projections, resources: resources, configuration: configuration, repository: repository)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> ViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Presentable coordination error, without credentials or private diagnostics.
public struct WorkspaceError: Hashable, Equatable {
    /// How the view should classify the failure.
    public var kind: WorkspaceErrorKind
    /// Safe explanation supplied by the host or reducer.
    public var message: String

    public init(kind: WorkspaceErrorKind, message: String) {
        self.kind = kind
        self.message = message
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.kind.serialize(serializer: serializer)
        try serializer.serialize_str(value: self.message)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceError {
        try deserializer.increase_container_depth()
        let kind = try WorkspaceErrorKind.deserialize(deserializer: deserializer)
        let message = try deserializer.deserialize_str()
        try deserializer.decrease_container_depth()
        return WorkspaceError(kind: kind, message: message)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceError {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Failure classification for safe loading and retry presentation.
indirect public enum WorkspaceErrorKind: Hashable, Equatable {
    /// Provider is temporarily unavailable; cached metadata may remain visible.
    case unavailable
    /// The host needs an authenticated coordination connection.
    case unauthenticated
    /// Workspace access was denied or revoked.
    case forbidden
    /// The workspace is absent or no longer visible.
    case notFound
    /// Provider does not implement this capability.
    case unsupported
    /// Host data violates scope, identity or binding invariants.
    case invalidData
    /// The requested navigation target is absent from current metadata.
    case invalidSelection

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .unavailable:
            try serializer.serialize_variant_index(value: 0)
        case .unauthenticated:
            try serializer.serialize_variant_index(value: 1)
        case .forbidden:
            try serializer.serialize_variant_index(value: 2)
        case .notFound:
            try serializer.serialize_variant_index(value: 3)
        case .unsupported:
            try serializer.serialize_variant_index(value: 4)
        case .invalidData:
            try serializer.serialize_variant_index(value: 5)
        case .invalidSelection:
            try serializer.serialize_variant_index(value: 6)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceErrorKind {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .unavailable
        case 1:
            try deserializer.decrease_container_depth()
            return .unauthenticated
        case 2:
            try deserializer.decrease_container_depth()
            return .forbidden
        case 3:
            try deserializer.decrease_container_depth()
            return .notFound
        case 4:
            try deserializer.decrease_container_depth()
            return .unsupported
        case 5:
            try deserializer.decrease_container_depth()
            return .invalidData
        case 6:
            try deserializer.decrease_container_depth()
            return .invalidSelection
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceErrorKind: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceErrorKind {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Shared client navigation actions. Host results enter through continuations only.
indirect public enum WorkspaceEvent: Hashable, Equatable {
    /// Discover or refresh available workspaces through configured host adapters.
    case load
    /// Select a visible workspace, loading members and connecting its chain.
    case selectWorkspace(String)
    /// Select an attached repository, or the whole managed workspace with `None`.
    case selectRepository(String?)
    /// Select a shared navigation destination in the current workspace.
    case navigate(NavigationSection)
    /// Refresh or retry selected workspace metadata and membership.
    case refreshWorkspace
    /// Refresh or retry current member activity independently of metadata.
    case refreshPresence
    /// Advance the host's Unix clock for peer activity expiry; older ticks are ignored.
    case tick(UInt64)
    /// Clear navigation and invalidate pending results, without deleting resources.
    case disconnect

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .load:
            try serializer.serialize_variant_index(value: 0)
        case .selectWorkspace(let x):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: x)
        case .selectRepository(let x):
            try serializer.serialize_variant_index(value: 2)
            try serializeOption(value: x, serializer: serializer) { value, serializer in
                try serializer.serialize_str(value: value)
            }
        case .navigate(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        case .refreshWorkspace:
            try serializer.serialize_variant_index(value: 4)
        case .refreshPresence:
            try serializer.serialize_variant_index(value: 5)
        case .tick(let x):
            try serializer.serialize_variant_index(value: 6)
            try serializer.serialize_u64(value: x)
        case .disconnect:
            try serializer.serialize_variant_index(value: 7)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceEvent {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .load
        case 1:
            let x = try deserializer.deserialize_str()
            try deserializer.decrease_container_depth()
            return .selectWorkspace(x)
        case 2:
            let x = try deserializeOption(deserializer: deserializer) { deserializer in
                try deserializer.deserialize_str()
            }
            try deserializer.decrease_container_depth()
            return .selectRepository(x)
        case 3:
            let x = try NavigationSection.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .navigate(x)
        case 4:
            try deserializer.decrease_container_depth()
            return .refreshWorkspace
        case 5:
            try deserializer.decrease_container_depth()
            return .refreshPresence
        case 6:
            let x = try deserializer.deserialize_u64()
            try deserializer.decrease_container_depth()
            return .tick(x)
        case 7:
            try deserializer.decrease_container_depth()
            return .disconnect
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceEvent: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceEvent {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Authorized workspace metadata and its single logical chain binding.
public struct WorkspaceInfo: Hashable, Equatable {
    /// Stable workspace identity, preserved when adopting managed coordination.
    public var id: String
    /// Display name.
    public var name: String
    /// Opaque engine-issued logical reference, not a storage URL or workspace ID.
    public var chain: String
    /// Authority-assigned workspace metadata revision.
    public var revision: UInt64
    /// Coordination adapter to use for this workspace.
    public var mode: WorkspaceMode
    /// Exactly one repository in standalone mode; zero or more in managed mode.
    public var repositories: [RepositoryInfo]

    public init(id: String, name: String, chain: String, revision: UInt64, mode: WorkspaceMode, repositories: [RepositoryInfo]) {
        self.id = id
        self.name = name
        self.chain = chain
        self.revision = revision
        self.mode = mode
        self.repositories = repositories
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_str(value: self.id)
        try serializer.serialize_str(value: self.name)
        try serializer.serialize_str(value: self.chain)
        try serializer.serialize_u64(value: self.revision)
        try self.mode.serialize(serializer: serializer)
        try serializeArray(value: self.repositories, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceInfo {
        try deserializer.increase_container_depth()
        let id = try deserializer.deserialize_str()
        let name = try deserializer.deserialize_str()
        let chain = try deserializer.deserialize_str()
        let revision = try deserializer.deserialize_u64()
        let mode = try WorkspaceMode.deserialize(deserializer: deserializer)
        let repositories = try deserializeArray(deserializer: deserializer) { deserializer in
            try RepositoryInfo.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return WorkspaceInfo(id: id, name: name, chain: chain, revision: revision, mode: mode, repositories: repositories)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceInfo {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Adapter supplying workspace metadata; independent of model-provider sign-in.
indirect public enum WorkspaceMode: Hashable, Equatable {
    /// One Git repository, local metadata and peer coordination without Offstage.
    case standalone
    /// Managed coordination for zero or more repositories.
    case managed

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .standalone:
            try serializer.serialize_variant_index(value: 0)
        case .managed:
            try serializer.serialize_variant_index(value: 1)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceMode {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .standalone
        case 1:
            try deserializer.decrease_container_depth()
            return .managed
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceMode: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceMode {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Read-only operations executed by authenticated host coordination adapters.
indirect public enum WorkspaceOperation: Hashable, Equatable {
    /// Discover all currently available authorized standalone/managed workspaces.
    /// The host supplies its configured connections; no sign-in is implied.
    case list
    /// Fetch a consistent workspace/member/resource-binding snapshot.
    case snapshot(workspaceId: String, mode: WorkspaceMode)
    /// Fetch current peer activity through the same authorized provider.
    case presence(workspaceId: String, mode: WorkspaceMode)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .list:
            try serializer.serialize_variant_index(value: 0)
        case .snapshot(let workspaceId, let mode):
            try serializer.serialize_variant_index(value: 1)
            try serializer.serialize_str(value: workspaceId)
            try mode.serialize(serializer: serializer)
        case .presence(let workspaceId, let mode):
            try serializer.serialize_variant_index(value: 2)
            try serializer.serialize_str(value: workspaceId)
            try mode.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceOperation {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .list
        case 1:
            let workspaceId = try deserializer.deserialize_str()
            let mode = try WorkspaceMode.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .snapshot(workspaceId: workspaceId, mode: mode)
        case 2:
            let workspaceId = try deserializer.deserialize_str()
            let mode = try WorkspaceMode.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .presence(workspaceId: workspaceId, mode: mode)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceOperation: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceOperation {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Loading status independent of last successfully loaded metadata.
indirect public enum WorkspaceRequestState: Hashable, Equatable {
    /// No request has been made.
    case idle
    /// Awaiting an adapter result; retained data is stale.
    case loading
    /// The last request succeeded, possibly with empty data.
    case ready
    /// The last request failed; retry is an explicit client action.
    case failed(WorkspaceError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .idle:
            try serializer.serialize_variant_index(value: 0)
        case .loading:
            try serializer.serialize_variant_index(value: 1)
        case .ready:
            try serializer.serialize_variant_index(value: 2)
        case .failed(let x):
            try serializer.serialize_variant_index(value: 3)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceRequestState {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            try deserializer.decrease_container_depth()
            return .idle
        case 1:
            try deserializer.decrease_container_depth()
            return .loading
        case 2:
            try deserializer.decrease_container_depth()
            return .ready
        case 3:
            let x = try WorkspaceError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .failed(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceRequestState: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceRequestState {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Named result for generated Swift/Kotlin codecs; matches [`WorkspaceOutput`].
indirect public enum WorkspaceResponse: Hashable, Equatable {
    /// Successful host response.
    case ok(WorkspaceResult)
    /// Explicit provider or validation failure.
    case err(WorkspaceError)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .ok(let x):
            try serializer.serialize_variant_index(value: 0)
            try x.serialize(serializer: serializer)
        case .err(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceResponse {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try WorkspaceResult.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .ok(x)
        case 1:
            let x = try WorkspaceError.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .err(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceResponse: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceResponse {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Host results are validated against their operation and workspace scope.
indirect public enum WorkspaceResult: Hashable, Equatable {
    /// Authorized directory replacement, including a known-empty directory.
    case directory([WorkspaceInfo])
    /// Selected workspace metadata.
    case snapshot(WorkspaceSnapshot)
    /// Selected workspace peer activity.
    case presence(PresenceSnapshot)

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        switch self {
        case .directory(let x):
            try serializer.serialize_variant_index(value: 0)
            try serializeArray(value: x, serializer: serializer) { item, serializer in
                try item.serialize(serializer: serializer)
            }
        case .snapshot(let x):
            try serializer.serialize_variant_index(value: 1)
            try x.serialize(serializer: serializer)
        case .presence(let x):
            try serializer.serialize_variant_index(value: 2)
            try x.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceResult {
        let index = try deserializer.deserialize_variant_index()
        try deserializer.increase_container_depth()
        switch index {
        case 0:
            let x = try deserializeArray(deserializer: deserializer) { deserializer in
                try WorkspaceInfo.deserialize(deserializer: deserializer)
            }
            try deserializer.decrease_container_depth()
            return .directory(x)
        case 1:
            let x = try WorkspaceSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .snapshot(x)
        case 2:
            let x = try PresenceSnapshot.deserialize(deserializer: deserializer)
            try deserializer.decrease_container_depth()
            return .presence(x)
        default: throw DeserializationError.invalidInput(issue: "Unknown variant index for WorkspaceResult: \(index)")
        }
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceResult {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Consistent authorized metadata for one workspace.
///
/// Resource IDs are bindings in this scope, not global ownership or access grants.
/// Resource operation/availability state belongs to the resources domain.
public struct WorkspaceSnapshot: Hashable, Equatable {
    /// Exact workspace and repository bindings at this snapshot.
    public var workspace: WorkspaceInfo
    /// Visible active and revoked memberships.
    public var members: [MemberInfo]
    /// Visible compute host bindings; IDs may also occur in other workspaces.
    public var hostIds: [String]
    /// Visible model provider bindings; IDs may also occur in other workspaces.
    public var providerIds: [String]

    public init(workspace: WorkspaceInfo, members: [MemberInfo], hostIds: [String], providerIds: [String]) {
        self.workspace = workspace
        self.members = members
        self.hostIds = hostIds
        self.providerIds = providerIds
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try self.workspace.serialize(serializer: serializer)
        try serializeArray(value: self.members, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try serializeArray(value: self.hostIds, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializeArray(value: self.providerIds, serializer: serializer) { item, serializer in
            try serializer.serialize_str(value: item)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceSnapshot {
        try deserializer.increase_container_depth()
        let workspace = try WorkspaceInfo.deserialize(deserializer: deserializer)
        let members = try deserializeArray(deserializer: deserializer) { deserializer in
            try MemberInfo.deserialize(deserializer: deserializer)
        }
        let hostIds = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let providerIds = try deserializeArray(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        try deserializer.decrease_container_depth()
        return WorkspaceSnapshot(workspace: workspace, members: members, hostIds: hostIds, providerIds: providerIds)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceSnapshot {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Workspace state consumed by every client surface.
public struct WorkspaceViewModel: Hashable, Equatable {
    /// Authorized workspace choices; freshness is given by `directory_state`.
    public var workspaces: [WorkspaceInfo]
    /// Workspace discovery progress/error.
    public var directoryState: WorkspaceRequestState
    /// Selected workspace identity, independent of the selected repository.
    public var selectedWorkspace: String?
    /// Selected repository; `None` means workspace-wide in managed mode.
    public var selectedRepository: String?
    /// Only the opaque chain reference is forwarded to the engine.
    public var chain: String?
    /// Resolved binding for the selected repository, when one is selected.
    public var repositoryBinding: RepositoryChainBinding?
    /// Explicit bindings for all repositories in the visible workspace directory.
    public var repositoryBindings: [RepositoryChainBinding]
    /// Shared navigation selection.
    public var section: NavigationSection
    /// Last successful selected workspace snapshot; load state shows staleness.
    public var snapshot: WorkspaceSnapshot?
    /// Selected workspace/member loading progress/error.
    public var snapshotState: WorkspaceRequestState
    /// Members with fresh peer activity, without conflating humans and hosts.
    public var members: [MemberView]
    /// Independent peer activity loading progress/error.
    public var presenceState: WorkspaceRequestState
    /// Invalid user selection without discarding a valid current context.
    public var selectionError: WorkspaceError?

    public init(workspaces: [WorkspaceInfo], directoryState: WorkspaceRequestState, selectedWorkspace: String?, selectedRepository: String?, chain: String?, repositoryBinding: RepositoryChainBinding?, repositoryBindings: [RepositoryChainBinding], section: NavigationSection, snapshot: WorkspaceSnapshot?, snapshotState: WorkspaceRequestState, members: [MemberView], presenceState: WorkspaceRequestState, selectionError: WorkspaceError?) {
        self.workspaces = workspaces
        self.directoryState = directoryState
        self.selectedWorkspace = selectedWorkspace
        self.selectedRepository = selectedRepository
        self.chain = chain
        self.repositoryBinding = repositoryBinding
        self.repositoryBindings = repositoryBindings
        self.section = section
        self.snapshot = snapshot
        self.snapshotState = snapshotState
        self.members = members
        self.presenceState = presenceState
        self.selectionError = selectionError
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializeArray(value: self.workspaces, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.directoryState.serialize(serializer: serializer)
        try serializeOption(value: self.selectedWorkspace, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.selectedRepository, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.chain, serializer: serializer) { value, serializer in
            try serializer.serialize_str(value: value)
        }
        try serializeOption(value: self.repositoryBinding, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializeArray(value: self.repositoryBindings, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.section.serialize(serializer: serializer)
        try serializeOption(value: self.snapshot, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try self.snapshotState.serialize(serializer: serializer)
        try serializeArray(value: self.members, serializer: serializer) { item, serializer in
            try item.serialize(serializer: serializer)
        }
        try self.presenceState.serialize(serializer: serializer)
        try serializeOption(value: self.selectionError, serializer: serializer) { value, serializer in
            try value.serialize(serializer: serializer)
        }
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorkspaceViewModel {
        try deserializer.increase_container_depth()
        let workspaces = try deserializeArray(deserializer: deserializer) { deserializer in
            try WorkspaceInfo.deserialize(deserializer: deserializer)
        }
        let directoryState = try WorkspaceRequestState.deserialize(deserializer: deserializer)
        let selectedWorkspace = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let selectedRepository = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let chain = try deserializeOption(deserializer: deserializer) { deserializer in
            try deserializer.deserialize_str()
        }
        let repositoryBinding = try deserializeOption(deserializer: deserializer) { deserializer in
            try RepositoryChainBinding.deserialize(deserializer: deserializer)
        }
        let repositoryBindings = try deserializeArray(deserializer: deserializer) { deserializer in
            try RepositoryChainBinding.deserialize(deserializer: deserializer)
        }
        let section = try NavigationSection.deserialize(deserializer: deserializer)
        let snapshot = try deserializeOption(deserializer: deserializer) { deserializer in
            try WorkspaceSnapshot.deserialize(deserializer: deserializer)
        }
        let snapshotState = try WorkspaceRequestState.deserialize(deserializer: deserializer)
        let members = try deserializeArray(deserializer: deserializer) { deserializer in
            try MemberView.deserialize(deserializer: deserializer)
        }
        let presenceState = try WorkspaceRequestState.deserialize(deserializer: deserializer)
        let selectionError = try deserializeOption(deserializer: deserializer) { deserializer in
            try WorkspaceError.deserialize(deserializer: deserializer)
        }
        try deserializer.decrease_container_depth()
        return WorkspaceViewModel(workspaces: workspaces, directoryState: directoryState, selectedWorkspace: selectedWorkspace, selectedRepository: selectedRepository, chain: chain, repositoryBinding: repositoryBinding, repositoryBindings: repositoryBindings, section: section, snapshot: snapshot, snapshotState: snapshotState, members: members, presenceState: presenceState, selectionError: selectionError)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorkspaceViewModel {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}

/// Changed paths counted from Git's porcelain output; rename pairs count once.
public struct WorktreeStatus: Hashable, Equatable {
    /// Paths with index changes.
    public var staged: UInt32
    /// Paths with working-tree changes.
    public var unstaged: UInt32
    /// Untracked paths or directories according to Git's normal status mode.
    public var untracked: UInt32
    /// Unmerged paths.
    public var conflicted: UInt32

    public init(staged: UInt32, unstaged: UInt32, untracked: UInt32, conflicted: UInt32) {
        self.staged = staged
        self.unstaged = unstaged
        self.untracked = untracked
        self.conflicted = conflicted
    }

    public func serialize<S: Serializer>(serializer: S) throws {
        try serializer.increase_container_depth()
        try serializer.serialize_u32(value: self.staged)
        try serializer.serialize_u32(value: self.unstaged)
        try serializer.serialize_u32(value: self.untracked)
        try serializer.serialize_u32(value: self.conflicted)
        try serializer.decrease_container_depth()
    }

    public func bincodeSerialize() throws -> [UInt8] {
        let serializer = BincodeSerializer.init();
        try self.serialize(serializer: serializer)
        return serializer.get_bytes()
    }

    public static func deserialize<D: Deserializer>(deserializer: D) throws -> WorktreeStatus {
        try deserializer.increase_container_depth()
        let staged = try deserializer.deserialize_u32()
        let unstaged = try deserializer.deserialize_u32()
        let untracked = try deserializer.deserialize_u32()
        let conflicted = try deserializer.deserialize_u32()
        try deserializer.decrease_container_depth()
        return WorktreeStatus(staged: staged, unstaged: unstaged, untracked: untracked, conflicted: conflicted)
    }

    public static func bincodeDeserialize(input: [UInt8]) throws -> WorktreeStatus {
        let deserializer = BincodeDeserializer.init(input: input);
        let obj = try deserialize(deserializer: deserializer)
        if deserializer.get_buffer_offset() < input.count {
            throw DeserializationError.invalidInput(issue: "Some input bytes were not read")
        }
        return obj
    }
}
