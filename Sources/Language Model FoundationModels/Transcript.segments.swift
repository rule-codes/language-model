#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Transcript {
            init(
                instructions: String,
                entries: [Language.Model.Entry],
                tools: [Language.Model.Tool.Declared]
            ) throws(Language.Model.Error) {
                var history: [Transcript.Entry] = []
                if !instructions.isEmpty || !tools.isEmpty {
                    history.append(
                        .instructions(
                            Transcript.Instructions(
                                segments: instructions.isEmpty ? [] : Self.segments(instructions),
                                toolDefinitions: tools.map { Transcript.ToolDefinition(tool: $0) }
                            )
                        )
                    )
                }
                var names: [String: String] = [:]
                for entry in entries {
                    switch entry {
                    case .person(let text):
                        history.append(.prompt(Transcript.Prompt(segments: Self.segments(text))))

                    case .model(let text, let uses):
                        if !text.isEmpty {
                            history.append(.response(Transcript.Response(segments: Self.segments(text))))
                        }
                        guard !uses.isEmpty else { continue }
                        let calls = try uses.map { use throws(Language.Model.Error) in try Transcript.ToolCall(use) }
                        for use in uses { names[use.id] = use.name }
                        history.append(.toolCalls(Transcript.ToolCalls(calls)))

                    case .result(let result):
                        guard let name = names[result.id] else {
                            throw Language.Model.Error(.rejected("The result \(result.id) answers no use before it."))
                        }
                        history.append(
                            .toolOutput(
                                Transcript.ToolOutput(id: result.id, toolName: name, segments: Self.segments(result.text))
                            )
                        )
                    }
                }
                self.init(entries: history)
            }

            static func segments(_ text: String) -> [Transcript.Segment] {
                [.text(Transcript.TextSegment(content: text))]
            }
        }
    #endif
#endif
