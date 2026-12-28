import IdleNative

// Limit the app-facing API to the state and actions used by the client.
// The wire format and the rest of the generated types stay behind the bridge.
public typealias ViewModel = IdleNative.ViewModel
public typealias SessionView = IdleNative.SessionView
public typealias SessionPromptView = IdleNative.SessionPromptView
public typealias SessionTranscript = IdleNative.SessionTranscript
public typealias TimelineRow = IdleNative.TimelineRow
public typealias TimelineGeometry = IdleNative.TimelineGeometry
public typealias TimelineSurfaceView = IdleNative.TimelineSurfaceView
public typealias TimelineEvent = IdleNative.TimelineEvent
public typealias OpenTarget = IdleNative.OpenTarget
