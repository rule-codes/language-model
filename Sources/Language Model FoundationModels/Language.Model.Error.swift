#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Error {
            init(_ error: any Swift.Error, tokens: Language.Model.Tokens?) {
                let reason: Language.Model.Cause =
                    switch error {
                    case is CancellationError: .cancelled
                    case is SystemLanguageModel.Error, LanguageModelError.timeout: .unreachable
                    case is GeneratedContent.ParsingError: .malformed
                    case let error as LanguageModelError: .rejected(error.debugDescription)
                    default: Task.isCancelled ? .cancelled : .rejected("\(error)")
                    }
                self.init(reason, tokens: tokens)
            }
        }
    #endif
#endif
