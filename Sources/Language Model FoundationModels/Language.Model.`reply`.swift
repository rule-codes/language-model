#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        public import FoundationModels
        public import Language_Model

        extension Language.Model {
            public init(_ system: SystemLanguageModel) {
                self.init(
                    { input throws(Language.Model.Error) in try await Self.reply(to: input.turn, from: system) },
                    availabilities: { _ in Language.Model.Availability.Updates(system) }
                )
            }
        }

        extension Language.Model {
            static func reply(
                to turn: Language.Model.Turn,
                from model: some FoundationModels.LanguageModel
            ) async throws(Language.Model.Error) -> Language.Model.Reply {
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
                    return Language.Model.Reply(text: text, tokens: Language.Model.Tokens(session.usage))
                } catch let error as LanguageModelSession.ToolCallError where error.underlyingError is Language.Model.Tool.Declared.Halt {
                    return Language.Model.Reply(session.transcript.dropFirst(history.count), usage: session.usage)
                } catch {
                    throw Language.Model.Error(error, tokens: Language.Model.Tokens(session.usage))
                }
            }
        }
    #endif
#endif
