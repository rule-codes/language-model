#if OpenAIChatCompletions
    import Language_Model
    import Language_Model_OpenAI_Chat_Completions
    import Language_Model_Test_Support
    import OpenAI
    import Testing
    import Time

    extension Language.Model.Completions {
        @Suite struct Unit {
            static let completions = Language.Model.Completions(model: "gpt-test", limit: 256)

            static let turn = Language.Model.Turn(
                instructions: "Answer briefly.",
                entries: [
                    .person("What is a tarn?"),
                    .model(
                        "Looking it up.",
                        uses: [.init(id: "call_1", name: "lookup", arguments: #"{"word":"tarn"}"#)]
                    ),
                    .result(.init(id: "call_1", text: "A small mountain lake.")),
                    .model("", uses: [.init(id: "call_2", name: "lookup", arguments: #"{"word":"cirque"}"#)]),
                    .result(.init(id: "call_2", text: "A bowl-shaped hollow.")),
                    .model("A mountain lake in a cirque."),
                    .person("Thanks."),
                ],
                tools: [
                    .init(
                        name: "lookup",
                        description: "Looks a word up.",
                        parameters: [
                            .init(name: "word", description: "The word."),
                            .init(name: "language", description: "The language.", required: false),
                        ]
                    )
                ]
            )

            static let documented = #"""
                {"model":"gpt-test","messages":[\#
                {"role":"system","content":"Answer briefly."},\#
                {"role":"user","content":"What is a tarn?"},\#
                {"role":"assistant","content":"Looking it up.","tool_calls":[{"id":"call_1","type":"function","function":{"name":"lookup","arguments":"{\"word\":\"tarn\"}"}}]},\#
                {"role":"tool","content":"A small mountain lake.","tool_call_id":"call_1"},\#
                {"role":"assistant","content":null,"tool_calls":[{"id":"call_2","type":"function","function":{"name":"lookup","arguments":"{\"word\":\"cirque\"}"}}]},\#
                {"role":"tool","content":"A bowl-shaped hollow.","tool_call_id":"call_2"},\#
                {"role":"assistant","content":"A mountain lake in a cirque."},\#
                {"role":"user","content":"Thanks."}],\#
                "tools":[{"type":"function","function":{"name":"lookup","description":"Looks a word up.",\#
                "parameters":{"type":"object","properties":{\#
                "word":{"type":"string","description":"The word."},\#
                "language":{"type":"string","description":"The language."}},\#
                "required":["word"]}}}],\#
                "max_completion_tokens":256}
                """#

            static let completion = OpenAI.Chat.Completions.Completion(
                id: "chatcmpl-1",
                created: 1_796_119_200,
                model: "gpt-test",
                choices: [
                    .init(
                        index: .zero,
                        message: .init(
                            content: "Let me look.",
                            toolCalls: [
                                .init(id: "call_a", name: "lookup", arguments: #"{"word":"tarn"}"#),
                                .init(id: "call_b", name: "lookup", arguments: #"{"word":"cirque"}"#),
                            ]
                        ),
                        finishReason: .toolCalls
                    )
                ],
                usage: .init(promptTokens: 30, completionTokens: 12, totalTokens: 42)
            )

            static let reply = Language.Model.Reply(
                text: "Let me look.",
                uses: [
                    .init(id: "call_a", name: "lookup", arguments: #"{"word":"tarn"}"#),
                    .init(id: "call_b", name: "lookup", arguments: #"{"word":"cirque"}"#),
                ],
                tokens: 42
            )

            actor Sent {
                var requests: [OpenAI.Chat.Completions.Request] = []
                func append(_ request: OpenAI.Chat.Completions.Request) { requests.append(request) }
            }

            static func api(
                _ answer: Result<OpenAI.Chat.Completions.Completion, OpenAI.Failure>,
                chunks: @escaping @Sendable () -> OpenAI.Chat.Completions.Chunks = { .init([]) },
                sent: Sent = Sent()
            ) -> OpenAI.Chat.Completions {
                OpenAI.Chat.Completions(
                    stream: { input throws(OpenAI.Failure) in
                        await sent.append(input.request)
                        if case .failure(let failure) = answer { throw failure }
                        return chunks()
                    },
                    create: { input throws(OpenAI.Failure) in
                        await sent.append(input.request)
                        return try answer.get()
                    }
                )
            }
        }
    }

    extension Language.Model.Completions.Unit {
        @Test func `a turn with every kind of entry writes the documented request`() throws {
            let body = Self.completions.request(Self.turn).bytes
            #expect(String(decoding: body, as: UTF8.self) == Self.documented)
            #expect(
                try OpenAI.Chat.Completions.Request(bytes: Array(Self.documented.utf8))
                    == Self.completions.request(Self.turn)
            )
        }

        @Test func `the request is the turn's request`() async throws {
            let sent = Sent()
            let model = Self.completions.model(over: Self.api(.success(Self.completion), sent: sent))
            _ = try await model(Self.turn)
            #expect(await sent.requests == [Self.completions.request(Self.turn)])
        }

        @Test func `a turn with no tools sends no tools`() {
            let request = Self.completions.request(.init(entries: [.person("Hi.")]))
            #expect(request.tools == nil)
            #expect(request.messages == [.user(.text("Hi."))])
        }

        @Test func `an answer with text, tool calls and usage reads back`() async throws {
            let model = Self.completions.model(over: Self.api(.success(Self.completion)))
            #expect(try await model(Self.turn) == Self.reply)
        }

        @Test func `an answer with text only and no usage reads back`() async throws {
            var completion = Self.completion
            completion.choices[0].message = .init(content: "A mountain lake.")
            completion.usage = nil
            let model = Self.completions.model(over: Self.api(.success(completion)))
            #expect(try await model(Self.turn) == .init(text: "A mountain lake."))
        }

        @Test func `a refusal fails with the status and the error's type and message`() async throws {
            let error = OpenAI.Error(message: "Slow down.", type: "rate_limit_exceeded")
            let model = Self.completions.model(over: Self.api(.failure(.refused(error, .init(429)))))
            await #expect(throws: Language.Model.Error(.rejected("429 rate_limit_exceeded: Slow down."))) {
                try await model(Self.turn)
            }
            let bare = Self.completions.model(over: Self.api(.failure(.refused(nil, .init(502)))))
            await #expect(throws: Language.Model.Error(.rejected("502"))) { try await bare(Self.turn) }
        }

        @Test func `an answer that cannot be read, or has no choice, is malformed`() async throws {
            var empty = Self.completion
            empty.choices = []
            for completions in [Self.api(.failure(.unreadable)), Self.api(.success(empty))] {
                let model = Self.completions.model(over: completions)
                await #expect(throws: Language.Model.Error.self) { try await model(Self.turn) }
                do throws(Language.Model.Error) {
                    _ = try await model(Self.turn)
                } catch {
                    #expect(error.reason == .malformed)
                }
            }
        }

        @Test func `an unreachable API fails`() async throws {
            await #expect(throws: Language.Model.Error(.unreachable)) {
                try await Self.completions.model(over: Self.api(.failure(.unreachable)))(Self.turn)
            }
        }

        @Test func `the bound is the request's size in bytes plus the answer's limit`() {
            let size = UInt(Self.completions.request(Self.turn).bytes.count)
            #expect(Self.completions.bound(Self.turn) == Language.Model.Tokens(.init(size + 256)))
        }

        @Test func `a metered model reserves the bound and settles with the answer's usage`()
            async throws
        {
            let ledger = Ledger()
            let meter = Language.Model.Meter(
                reserve: { input throws(Language.Model.Meter.Error) in
                    await ledger.reserve(input.tokens)
                    return try Language.Model.Reservation(
                        tokens: input.tokens,
                        at: Time.Instant(secondsSinceUnixEpoch: 1_796_119_200),
                        in: .init { _ in .utc }
                    )
                },
                settle: { input in await ledger.settle(input.used) }
            )
            let model = Self.completions.model(over: Self.api(.success(Self.completion)))
                .metered(by: meter, bound: Self.completions.bound)
            _ = try await model(Self.turn)
            #expect(await ledger.reserved == [Self.completions.bound(Self.turn)])
            #expect(await ledger.used == [42])
        }

        actor Ledger {
            var reserved: [Language.Model.Tokens] = []
            var used: [Language.Model.Tokens] = []

            func reserve(_ tokens: Language.Model.Tokens) { reserved.append(tokens) }

            func settle(_ tokens: Language.Model.Tokens) { used.append(tokens) }
        }
    }
#endif
