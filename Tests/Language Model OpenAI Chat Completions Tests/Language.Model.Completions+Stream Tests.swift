#if OpenAIChatCompletions
    import Language_Model
    import Language_Model_OpenAI_Chat_Completions
    import OpenAI
    import Testing

    extension Language.Model.Completions.Unit {
        typealias Chunk = OpenAI.Chat.Completions.Chunk

        static func chunk(_ delta: Chunk.Delta, finish: OpenAI.Chat.Completions.Finish? = nil) -> Chunk {
            Chunk(
                id: "chatcmpl-1",
                created: 1_796_119_200,
                model: "gpt-test",
                choices: [.init(index: .zero, delta: delta, finishReason: finish)]
            )
        }

        static let events: [OpenAI.Chat.Completions.Stream.Event] = [
            .chunk(chunk(.init(role: .assistant, content: "Let "))),
            .chunk(chunk(.init(content: "me look."))),
            .chunk(
                chunk(
                    .init(toolCalls: [.init(index: .zero, id: "call_a", name: "lookup", arguments: #"{"wo"#)])
                )
            ),
            .chunk(
                chunk(
                    .init(toolCalls: [
                        .init(index: .zero, arguments: #"rd":"tarn"}"#),
                        .init(
                            index: Ordinal(1),
                            id: "call_b",
                            name: "lookup",
                            arguments: #"{"word":"cirque"}"#
                        ),
                    ])
                )
            ),
            .chunk(chunk(.init(), finish: .toolCalls)),
            .chunk(
                Chunk(
                    id: "chatcmpl-1",
                    created: 1_796_119_200,
                    model: "gpt-test",
                    choices: [],
                    usage: .init(promptTokens: 30, completionTokens: 12, totalTokens: 42)
                )
            ),
            .done,
        ]

        static func body(_ events: [OpenAI.Chat.Completions.Stream.Event], size: Int) -> [[Byte]] {
            let bytes = [Byte](utf8: events.map { "data: \($0.data)\n\n" }.joined())
            return stride(from: 0, to: bytes.count, by: size).map {
                Array(bytes[$0..<min($0 + size, bytes.count)])
            }
        }

        actor Pieces {
            var texts: [String] = []
            func append(_ text: String) { texts.append(text) }
        }

        static func chunks(_ pieces: [[Byte]]) -> OpenAI.Chat.Completions.Chunks {
            OpenAI.Chat.Completions.Chunks(
                AsyncStream<[Byte]> { continuation in
                    for piece in pieces { continuation.yield(piece) }
                    continuation.finish()
                }
            )
        }

        static func streaming(
            _ pieces: [[Byte]],
            sent: Sent = Sent()
        ) -> OpenAI.Chat.Completions {
            Self.api(.success(Self.completion), chunks: { Self.chunks(pieces) }, sent: sent)
        }

        @Test(arguments: [1, 7, 64, 100_000])
        func `the streamed answer equals the unstreamed one for the same events`(size: Int) async throws {
            let pieces = Pieces()
            let streamed = Self.completions.model(
                over: Self.streaming(Self.body(Self.events, size: size))
            ) {
                await pieces.append($0)
            }
            let unstreamed = Self.completions.model(over: Self.api(.success(Self.completion)))
            let reply = try await streamed(Self.turn)
            #expect(reply == Self.reply)
            #expect(try await unstreamed(Self.turn) == reply)
            #expect(await pieces.texts == ["Let ", "me look."])
        }

        @Test func `a streamed request asks for a stream with its usage`() async throws {
            let sent = Sent()
            let model = Self.completions.model(over: Self.streaming(Self.body(Self.events, size: 64), sent: sent)) { _ in }
            _ = try await model(Self.turn)
            var expected = Self.completions.request(Self.turn)
            expected.stream = true
            expected.streamOptions = .init(includeUsage: true)
            #expect(await sent.requests == [expected])
            #expect(Self.completions.request(streaming: Self.turn) == expected)
        }

        @Test func `a stream that ends without done reads to its end`() async throws {
            let model = Self.completions.model(
                over: Self.streaming(Self.body(Array(Self.events.dropLast()), size: 5))
            ) { _ in }
            #expect(try await model(Self.turn) == Self.reply)
        }

        @Test func `a refused stream fails with its status`() async throws {
            let model = Self.completions.model(over: Self.api(.failure(.refused(nil, .init(401))))) { _ in }
            await #expect(throws: Language.Model.Error(.rejected("401"))) { try await model(Self.turn) }
        }

        @Test func `a malformed event fails`() async throws {
            let chunks =
                Self.body(Array(Self.events.prefix(2)), size: 64) + [[Byte](utf8: "data: {oops\n\n")]
            let model = Self.completions.model(over: Self.streaming(chunks)) { _ in }
            await #expect(throws: Language.Model.Error(.malformed)) { try await model(Self.turn) }
        }

        @Test func `tool-call deltas without a name fail`() async throws {
            let events: [OpenAI.Chat.Completions.Stream.Event] = [
                .chunk(Self.chunk(.init(toolCalls: [.init(index: .zero, id: "call_a", arguments: "{}")]))),
                .done,
            ]
            let model = Self.completions.model(over: Self.streaming(Self.body(events, size: 64))) { _ in }
            await #expect(throws: Language.Model.Error(.malformed)) { try await model(Self.turn) }
        }

        @Test func `a body that breaks fails as unreachable, with the usage read before`() async throws {
            struct Broken: Swift.Error {}
            let client = Self.api(
                .success(Self.completion),
                chunks: {
                    OpenAI.Chat.Completions.Chunks(
                        AsyncThrowingStream<[Byte], any Swift.Error> { continuation in
                            for piece in Self.body(Array(Self.events.prefix(1)), size: 64) { continuation.yield(piece) }
                            continuation.finish(throwing: Broken())
                        }
                    )
                }
            )
            let model = Self.completions.model(over: client) { _ in }
            await #expect(throws: Language.Model.Error(.unreachable)) { try await model(Self.turn) }
        }
    }
#endif
