#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Pieces {
            init(to turn: Language.Model.Turn, from model: some FoundationModels.LanguageModel & Sendable) {
                guard turn.shape == nil else {
                    self = .one { () async throws(Language.Model.Error) -> Language.Model.Reply in
                        try await Language.Model.Turn.Session(turn, with: model).reply()
                    }
                    return
                }
                self.init({
                    var reader: Reader?
                    return { () async throws(Language.Model.Error) -> Language.Model.Reply? in
                        var current =
                            if let reader { reader } else { try Reader(Language.Model.Turn.Session(turn, with: model)) }
                        defer { reader = current }
                        return try await current.next()
                    }
                })
            }
        }
    #endif
#endif
