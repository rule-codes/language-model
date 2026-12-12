#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Language_Model
    import Language_Model_OpenAI_Chat_Completions
    import OpenAI
    import Testing

    extension Allocations {
        static let completion = OpenAI.Chat.Completions.Completion(
            id: "chatcmpl-1",
            created: 1_796_119_200,
            model: "gpt-test",
            choices: [
                .init(
                    index: .zero,
                    message: .init(
                        content: "Let me look.",
                        toolCalls: [.init(id: "call_a", name: "lookup", arguments: #"{"word":"tarn"}"#)]
                    ),
                    finishReason: .toolCalls
                )
            ],
            usage: .init(promptTokens: 30, completionTokens: 12, totalTokens: 42)
        )

        static let api = OpenAI.Chat.Completions(
            stream: { _ throws(OpenAI.Failure) in .init([]) },
            create: { _ throws(OpenAI.Failure) in Self.completion }
        )

        @Test
        func `Completions of a turn with one tool`() {
            let completions = Language.Model.Completions(model: "gpt-test", limit: 256)
            let limit: Language.Model.Tokens = 256
            let turn = Language.Model.Turn(
                instructions: "Answer briefly.",
                entries: [.person("What is a tarn?")],
                tools: [.init(name: "lookup", description: "Looks a word up.", parameters: [.init(name: "word", description: "The word.")])]
            )
            Self.record("Language.Model.Completions.init(model:limit:)", expected: 0) {
                Benchmark.consume(Language.Model.Completions(model: "gpt-test", limit: limit))
            }
            Self.record("Language.Model.Completions.bound(_:)", expected: 27) { Benchmark.consume(completions.bound(turn)) }
            Self.record("Language.Model.Completions.request(_:)", expected: 8) { Benchmark.consume(completions.request(turn)) }
            Self.record("Language.Model.Completions.request(streaming:)", expected: 8) {
                Benchmark.consume(completions.request(streaming: turn))
            }
            Self.record("Language.Model.Completions.model(over:)", expected: 1) {
                Benchmark.consume(completions.model(over: Self.api))
            }
            Self.record("Language.Model.Completions.model(over:text:)", expected: 1) {
                Benchmark.consume(completions.model(over: Self.api) { _ in })
            }
            Self.record("Language.Model.Completions.reply(_:)", expected: 1) {
                do throws(Language.Model.Error) {
                    Benchmark.consume(try completions.reply(Self.completion))
                } catch {}
            }
        }
    }
#endif
