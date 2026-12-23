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
                self = try await Language.Model.Turn.Session(turn, with: model).reply()
            }
        }
    #endif
#endif
