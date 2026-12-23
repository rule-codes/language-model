#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Reply {
            init(_ entries: some Swift.Sequence<Transcript.Entry>, usage: LanguageModelSession.Usage) {
                var text = ""
                var uses: [Language.Model.Use] = []
                for entry in entries {
                    switch entry {
                    case .response(let response):
                        for case .text(let segment) in response.segments { text += segment.content }

                    case .toolCalls(let calls):
                        uses += calls.map { call in
                            Language.Model.Use(id: call.id, name: call.toolName, arguments: call.arguments.jsonString)
                        }

                    default:
                        continue
                    }
                }
                self.init(text: text, uses: uses, tokens: Language.Model.Tokens(usage))
            }
        }

        extension Language.Model.Reply {
            init(
                to turn: Language.Model.Turn,
                from model: some FoundationModels.LanguageModel
            ) async throws(Language.Model.Error) {
                var entries = turn.entries
                var prompt = ""
                if case .person(let text)? = entries.last {
                    prompt = text
                    entries.removeLast()
                }
                let tools = try turn.tools.map { tool throws(Language.Model.Error) in try Language.Model.Tool.Declared(tool) }
                let schema = try turn.shape.map { shape throws(Language.Model.Error) in try GenerationSchema(shape) }
                let history = try Transcript(instructions: turn.instructions, entries: entries, tools: tools)
                let session = LanguageModelSession(model: model, tools: tools, transcript: history)
                session.transcriptErrorHandlingPolicy = .preserveTranscript
                do {
                    let text =
                        if let schema {
                            try await session.respond(to: Prompt(prompt), schema: schema).content.jsonString
                        } else {
                            try await session.respond(to: Prompt(prompt)).content
                        }
                    self.init(text: text, tokens: Language.Model.Tokens(session.usage))
                } catch let error as LanguageModelSession.ToolCallError where error.underlyingError is Language.Model.Tool.Declared.Halt {
                    self.init(session.transcript.dropFirst(history.count), usage: session.usage)
                } catch {
                    throw Language.Model.Error(error, tokens: Language.Model.Tokens(session.usage))
                }
            }
        }
    #endif
#endif
