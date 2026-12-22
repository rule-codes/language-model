#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Availability {
            init(_ availability: SystemLanguageModel.Availability) {
                switch availability {
                case .available: self = .available
                case .unavailable(.appleIntelligenceNotEnabled): self = .unavailable(.off)
                case .unavailable(.modelNotReady): self = .unavailable(.preparing)
                case .unavailable: self = .unavailable(.ineligible)
                }
            }
        }
    #endif
#endif
