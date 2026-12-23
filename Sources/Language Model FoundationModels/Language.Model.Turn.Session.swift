#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Turn {
            struct Session {
                let session: LanguageModelSession
                let prompt: Prompt
                let schema: GenerationSchema?
                let history: Int

                init(
                    _ turn: Language.Model.Turn,
                    with model: some FoundationModels.LanguageModel
                ) throws(Language.Model.Error) {
                    var entries = turn.entries
                    var prompt = ""
                    if case .person(let text)? = entries.last {
                        prompt = text
                        entries.removeLast()
                    }
                    let tools = try turn.tools.map { tool throws(Language.Model.Error) in try Language.Model.Tool.Declared(tool) }
                    let schema = try turn.shape.map { shape throws(Language.Model.Error) in try GenerationSchema(shape) }
                    let history = try Transcript(instructions: turn.instructions, entries: entries, tools: tools)
                    self.session = LanguageModelSession(model: model, tools: tools, transcript: history)
                    self.session.transcriptErrorHandlingPolicy = .preserveTranscript
                    self.prompt = Prompt(prompt)
                    self.schema = schema
                    self.history = history.count
                }
            }
        }

        extension Language.Model.Turn.Session {
            var tokens: Language.Model.Tokens? { Language.Model.Tokens(session.usage) }

            func reply() async throws(Language.Model.Error) -> Language.Model.Reply {
                do throws(any Swift.Error) {
                    let text =
                        if let schema {
                            try await session.respond(to: prompt, schema: schema).content.jsonString
                        } else {
                            try await session.respond(to: prompt).content
                        }
                    return Language.Model.Reply(text: text, tokens: tokens)
                } catch {
                    return try halted(error)
                }
            }

            func halted(_ error: any Swift.Error) throws(Language.Model.Error) -> Language.Model.Reply {
                guard let call = error as? LanguageModelSession.ToolCallError,
                    call.underlyingError is Language.Model.Tool.Declared.Halt
                else { throw Language.Model.Error(error, tokens: tokens) }
                return Language.Model.Reply(session.transcript.dropFirst(history), usage: session.usage)
            }
        }
    #endif
#endif
