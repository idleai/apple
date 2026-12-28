import SwiftUI

struct PromptEditor: NSViewRepresentable {
    typealias NSViewType = NSScrollView
    @Binding var value: String
    let submit: () -> Void
    class Input: NSTextView {
        var send: (() -> Void)?
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            if event.type == .keyDown, event.keyCode == 36 || event.keyCode == 76,
                event.modifierFlags.intersection([.command, .control, .option, .shift]) == .command
            {
                if !event.isARepeat && !hasMarkedText() { send?() }
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
    }
    class Coordinator: NSObject, NSTextViewDelegate {
        var value: Binding<String>
        init(_ value: Binding<String>) { self.value = value }
        func textDidChange(_ notification: Notification) {
            if let view = notification.object as? NSTextView, !view.hasMarkedText() {
                value.wrappedValue = view.string
            }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator($value) }
    func makeNSView(context: NSViewRepresentableContext<PromptEditor>) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        let input = Input(frame: .zero)
        input.isRichText = false
        input.drawsBackground = false
        input.textColor = .labelColor
        input.font = .systemFont(ofSize: 14)
        input.isHorizontallyResizable = false
        input.isVerticallyResizable = true
        input.autoresizingMask = [.width]
        input.textContainer?.widthTracksTextView = true
        input.isAutomaticQuoteSubstitutionEnabled = false
        input.isAutomaticDashSubstitutionEnabled = false
        input.delegate = context.coordinator
        input.send = submit
        input.string = value
        input.setAccessibilityLabel("Write a message")
        scroll.documentView = input
        DispatchQueue.main.async { input.window?.makeFirstResponder(input) }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: NSViewRepresentableContext<PromptEditor>) {
        context.coordinator.value = $value
        if let input = scroll.documentView as? Input, !input.hasMarkedText(), input.string != value {
            input.string = value
        }
    }
}
