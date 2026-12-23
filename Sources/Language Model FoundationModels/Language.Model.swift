#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        public import FoundationModels
        public import Language_Model

        extension Language.Model {
            public init(_ system: SystemLanguageModel) {
                self.init(
                    { input throws(Language.Model.Error) in try await Reply(to: input.turn, from: system) },
                    stream: { input in Pieces(to: input.turn, from: system) },
                    availabilities: { _ in Language.Model.Availability.Updates(system) }
                )
            }
        }
    #endif
#endif
