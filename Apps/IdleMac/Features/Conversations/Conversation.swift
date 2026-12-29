import IdleKit
import SwiftUI

struct Conversation: View {
    @EnvironmentObject var w: Workspace
    @FocusState private var typing: Bool
    var body: some View {
        if let session = w.session {
            let id = session.session.id
            let prompts = w.prompts(id)
            let pending = prompts.last.map { w.answer($0) == nil } ?? false
            VStack(spacing: 0) {
                HStack {
                    Text(session.session.title).font(.headline).lineLimit(1)
                    Spacer()
                    if let parent = session.session.parent {
                        Button("Parent Session") { w.select(parent) }.buttonStyle(.link)
                    }
                    Button("New Linked Session") { w.newSession(parent: id) }.buttonStyle(.link)
                }.padding(.horizontal, 16).frame(height: 45)
                Divider()
                if prompts.isEmpty {
                    ContentUnavailableView {
                        Label("Start the conversation", systemImage: "bubble.left.and.text.bubble.right")
                    } description: {
                        Text("This session is empty. Send the first message when you’re ready.")
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 18) {
                                ForEach(prompts, id: \.input.request.requestId) { prompt in
                                    VStack(alignment: .leading, spacing: 10) {
                                        Label("You", systemImage: "person.crop.circle").font(.headline)
                                            .foregroundStyle(.secondary)
                                        Text(verbatim: prompt.text ?? "Prompt unavailable").textSelection(.enabled)
                                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                            .background(Color.tintFill, in: RoundedRectangle(cornerRadius: 9))
                                        if let reply = w.answer(prompt) {
                                            Label(
                                                reply.status,
                                                systemImage: reply.status == "Succeeded"
                                                    ? "checkmark.circle" : "exclamationmark.circle"
                                            )
                                            .font(.caption.bold()).foregroundStyle(
                                                reply.status == "Succeeded" ? Color.green : Color.orange)
                                            Text(verbatim: reply.text).textSelection(.enabled).lineSpacing(3)
                                        } else if w.sending == id {
                                            HStack {
                                                ProgressView().controlSize(.small)
                                                Text("Working…").foregroundStyle(.secondary)
                                            }
                                            if !w.output.isEmpty {
                                                Text(verbatim: w.output).textSelection(.enabled)
                                            }
                                        } else {
                                            Label(
                                                "Delivery is unresolved. Refresh to check the original request.",
                                                systemImage: "clock"
                                            ).foregroundStyle(.orange)
                                            Button("New Linked Session") { w.newSession(parent: id) }
                                        }
                                    }.padding(14).contentShape(Rectangle()).onTapGesture {
                                        w.selectedTurn = prompt
                                        w.inspector = true
                                    }
                                    Divider()
                                }
                                Color.clear.frame(height: 1).id("last")
                            }.padding(10)
                        }.onAppear { proxy.scrollTo("last") }.onChange(of: prompts.count) { _, _ in
                            proxy.scrollTo("last")
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Label(session.session.title, systemImage: "bubble.left").font(.caption.bold()).lineLimit(1)
                        Text("·  This Mac").font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        if let provider = w.provider {
                            Text(provider.label).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    let draft = Binding(get: { w.drafts[id] ?? "" }, set: { w.updateDraft($0, session: id) })
                    PromptEditor(value: draft, submit: w.send).frame(minHeight: 58, maxHeight: 98).id(id)
                    HStack {
                        if !session.actions.contains(.submitInput) {
                            Button("Set up a provider to send") { w.panel = .providers }.buttonStyle(.link)
                        } else {
                            Text("Return for a new line").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if w.sending == id {
                            Button("Stop", systemImage: "stop.fill") { w.stop() }.tint(.red)
                        } else {
                            Text("⌘ Return").font(.caption).foregroundStyle(.secondary)
                            Button("Send", systemImage: "arrow.up") { w.send() }.buttonStyle(.borderedProminent)
                                .disabled(
                                    pending || !session.actions.contains(.submitInput)
                                        || draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                                            .isEmpty
                                        || w.hasRunning)
                        }
                    }
                }.padding(13).background(Color.tintFill, in: RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(.quaternary)).padding(12)
            }
        } else {
            ContentUnavailableView("Session unavailable", systemImage: "bubble.left")
        }
    }
}
