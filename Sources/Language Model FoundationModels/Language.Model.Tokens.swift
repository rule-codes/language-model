#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import Cardinal
        import FoundationModels
        import Language_Model

        extension Language.Model.Tokens {
            init?(_ usage: LanguageModelSession.Usage) {
                guard usage.totalTokenCount > 0 else { return nil }
                self.init(Cardinal(UInt(usage.totalTokenCount)))
            }
        }
    #endif
#endif
