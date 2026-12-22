#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model
        import Observation

        extension Language.Model.Availability.Updates {
            init(_ system: SystemLanguageModel) {
                self.init(
                    AsyncStream { continuation in
                        let watch = Task {
                            var last: Language.Model.Availability?
                            for await next in Observations({ Language.Model.Availability(system.availability) }) where next != last {
                                last = next
                                continuation.yield(next)
                            }
                            continuation.finish()
                        }
                        continuation.onTermination = { _ in watch.cancel() }
                    }
                )
            }
        }
    #endif
#endif
