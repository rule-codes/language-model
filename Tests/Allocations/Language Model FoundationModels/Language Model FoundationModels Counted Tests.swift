#if os(macOS) && !DEBUG
    import Benchmark
    import FoundationModels
    import Language_Model
    import Language_Model_FoundationModels
    import Testing

    extension Allocations {
        @Test(.timeLimit(.minutes(1)))
        func `A model over the one on the device`() {
            let system = SystemLanguageModel.default
            Self.record("Language.Model.init(_:)", expected: 0) {
                Benchmark.consume(Language.Model(system))
            }
        }
    }
#endif
