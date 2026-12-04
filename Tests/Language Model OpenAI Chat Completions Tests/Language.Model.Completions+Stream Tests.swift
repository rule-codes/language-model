#if OpenAIChatCompletions
    import Language
    import Byte
    import HTTP
    import HTTP_Client
    import Language_Model
    import Language_Model_OpenAI_Chat_Completions
    import OpenAI_Chat_Completions
    import Ordinal
    import RFC_9110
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

        /// The events of a stream that answers as `completion` does.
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

        /// The events as `text/event-stream` bytes, cut into pieces of `size` bytes.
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

        actor Captured {
            var requests: [IETF.RFC.`9110`.Message.Request<[Byte]>] = []
            func append(_ request: IETF.RFC.`9110`.Message.Request<[Byte]>) { requests.append(request) }
        }

        static func streaming(
            status: IETF.RFC.`9110`.Status = .ok,
            chunks: [[Byte]],
            captured: Captured = Captured()
        ) -> HTTP.Client.Streaming {
            HTTP.Client.Streaming.answered { request in
                await captured.append(request)
                return .init(status: status, content: HTTP.Client.Body(chunks: chunks))
            }
        }

        @Test(arguments: [1, 7, 64, 100_000])
        func `the streamed answer equals the unstreamed one for the same events`(size: Int) async throws {
            let pieces = Pieces()
            let streamed = Self.completions.model(
                over: Self.streaming(chunks: Self.body(Self.events, size: size))
            ) {
                await pieces.append($0)
            }
            let unstreamed = Self.completions.model(over: Self.client(body: Self.completion.bytes))
            let reply = try await streamed(Self.turn)
            #expect(reply == Self.reply)
            #expect(try await unstreamed(Self.turn) == reply)
            #expect(await pieces.texts == ["Let ", "me look."])
        }

        @Test func `a streamed request asks for a stream with its usage`() async throws {
            let captured = Captured()
            let model = Self.completions.model(
                over: Self.streaming(chunks: Self.body(Self.events, size: 64), captured: captured)
            ) { _ in }
            _ = try await model(Self.turn)
            let request = try #require(await captured.requests.first)
            var expected = Self.completions.request(Self.turn)
            expected.stream = true
            expected.streamOptions = .init(includeUsage: true)
            #expect(request.content.map { Array($0.bitPatterns) } == expected.bytes)
            #expect(Self.completions.request(streaming: Self.turn) == expected)
            #expect(request.headers[.accept].map(\.rawValue) == ["text/event-stream"])
        }

        @Test func `a stream that ends without done reads to its end`() async throws {
            let model = Self.completions.model(
                over: Self.streaming(chunks: Self.body(Array(Self.events.dropLast()), size: 5))
            ) { _ in }
            #expect(try await model(Self.turn) == Self.reply)
        }

        @Test func `a streamed answer whose status is not 200 fails`() async throws {
            let error = OpenAI.Chat.Completions.Error(message: "Bad key.", type: "invalid_request_error")
            let model = Self.completions.model(
                over: Self.streaming(status: .init(401), chunks: [[Byte](bitPatterns: error.bytes)])
            ) { _ in }
            await #expect(throws: Language.Model.Error(.rejected("401 invalid_request_error: Bad key."))) {
                try await model(Self.turn)
            }
        }

        @Test func `a malformed event fails`() async throws {
            let chunks =
                Self.body(Array(Self.events.prefix(2)), size: 64) + [[Byte](utf8: "data: {oops\n\n")]
            let model = Self.completions.model(over: Self.streaming(chunks: chunks)) { _ in }
            await #expect(throws: Language.Model.Error(.malformed)) { try await model(Self.turn) }
        }

        @Test func `tool-call deltas without a name fail`() async throws {
            let events: [OpenAI.Chat.Completions.Stream.Event] = [
                .chunk(Self.chunk(.init(toolCalls: [.init(index: .zero, id: "call_a", arguments: "{}")]))),
                .done,
            ]
            let model = Self.completions.model(over: Self.streaming(chunks: Self.body(events, size: 64))) { _ in }
            await #expect(throws: Language.Model.Error(.malformed)) { try await model(Self.turn) }
        }

        @Test func `a body that breaks fails as unreachable, with the usage read before`() async throws {
            let client = HTTP.Client.Streaming.answered { _ in
                .init(
                    status: .ok,
                    content: HTTP.Client.Body {
                        var rest = Self.body(Array(Self.events.prefix(1)), size: 64)[...]
                        return HTTP.Client.Reader { () async throws(HTTP.Client.Error) -> [Byte]? in
                            guard let chunk = rest.popFirst() else { throw .interrupted }
                            return chunk
                        }
                    }
                )
            }
            let model = Self.completions.model(over: client) { _ in }
            await #expect(throws: Language.Model.Error(.unreachable)) { try await model(Self.turn) }
        }
    }
#endif
