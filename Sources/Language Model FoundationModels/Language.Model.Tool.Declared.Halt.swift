#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import Language_Model

        extension Language.Model.Tool.Declared {
            struct Halt: Swift.Error {}
        }
    #endif
#endif
