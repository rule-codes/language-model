#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import IETF_RFC_8259
        import JSON_Schema
        import Language_Model
        import Testing

        @testable import Language_Model_FoundationModels

        extension Language.Model {
            @Suite struct `FoundationModels Tests` {
                static let tool = Language.Model.Tool(
                    name: "weather",
                    description: "Gives the weather of a city",
                    parameters: [
                        .init(name: "city", description: "The city"),
                        .init(name: "day", description: "The day", required: false),
                    ]
                )

                static let uses = [
                    Language.Model.Use(id: "a", name: "weather", arguments: #"{"city": "Paris"}"#),
                    Language.Model.Use(id: "b", name: "weather", arguments: #"{"city": "Rome"}"#),
                ]

                static func shape() throws -> JSON_Schema {
                    try JSON_Schema([
                        "type": "object",
                        "properties": [
                            "sender": ["type": "string", "description": "Who sent it"],
                            "pages": ["type": "integer", "minimum": 1, "maximum": 9],
                            "tags": ["type": "array", "items": ["enum": ["bill", "letter"]], "maxItems": 2],
                            "place": ["$ref": "#/$defs/place"],
                        ],
                        "required": ["sender", "pages"],
                        "$defs": ["place": ["type": "object", "properties": ["city": ["type": ["string", "null"]]]]],
                    ])
                }

                @Test(.timeLimit(.minutes(1))) func `a reply carries the text and the tokens`() async throws {
                    let turn = Language.Model.Turn(instructions: "Be short.", entries: [.person("Hello.")])
                    let reply = try await Language.Model.Reply(to: turn, from: Rehearsal(answer: .text("Hi.")))
                    #expect(reply == Language.Model.Reply(text: "Hi.", tokens: 13))
                }

                @Test(.timeLimit(.minutes(1))) func `the uses of a round come back unanswered, with their ids`() async throws {
                    let turn = Language.Model.Turn(entries: [.person("The weather in Paris and Rome?")], tools: [Self.tool])
                    let reply = try await Language.Model.Reply(to: turn, from: Rehearsal(answer: .calls(Self.uses)))
                    #expect(reply.uses.map(\.id) == ["a", "b"])
                    #expect(reply.uses.map(\.name) == ["weather", "weather"])
                    #expect(reply.uses.map(\.arguments) == Self.uses.map(\.arguments))
                }

                @Test(.timeLimit(.minutes(1))) func `the pieces of a streamed text joined are the reply`() async throws {
                    let turn = Language.Model.Turn(entries: [.person("Hello.")])
                    for answer in [Rehearsal.Answer.text("Hi."), .parts(["A ", "mountain ", "lake."], uses: [])] {
                        let finished = try await Language.Model.Reply(to: turn, from: Rehearsal(answer: answer))
                        let streamed = try await Pieces(to: turn, from: Rehearsal(answer: answer)).reply()
                        #expect(streamed == finished)
                    }
                }

                @Test(.timeLimit(.minutes(1))) func `a use whose arguments come in parts is one whole piece`() async throws {
                    let turn = Language.Model.Turn(entries: [.person("The weather in Paris and Rome?")], tools: [Self.tool])
                    var uses: [[Language.Model.Use]] = []
                    for try await piece in Pieces(to: turn, from: Rehearsal(answer: .parts([], uses: Self.uses))) {
                        uses.append(piece.uses)
                    }
                    #expect(uses.filter { !$0.isEmpty }.map { $0.map(\.id) } == [["a", "b"]])
                    #expect(uses.joined().map(\.arguments) == Self.uses.map(\.arguments))
                }

                @Test(.timeLimit(.minutes(1))) func `a streamed error at the start and in the middle is the finished form's error`() async throws {
                    let turn = Language.Model.Turn(entries: [.person("Hello.")])
                    for answer in [Rehearsal.Answer.timeout, .broken("Half ")] {
                        let error = await #expect(throws: Language.Model.Error.self) {
                            _ = try await Pieces(to: turn, from: Rehearsal(answer: answer)).reply()
                        }
                        #expect(error?.reason == .unreachable)
                    }
                }

                @Test(.timeLimit(.minutes(1))) func `a shaped answer comes as one piece`() async throws {
                    let turn = Language.Model.Turn(entries: [.person("Read it.")], shape: try Self.shape())
                    let answer = Rehearsal.Answer.parts([#"{"sender": "Ada","#, #" "pages": 2}"#], uses: [])
                    var pieces: [Language.Model.Reply] = []
                    for try await piece in Pieces(to: turn, from: Rehearsal(answer: answer)) { pieces.append(piece) }
                    #expect(pieces.count == 1)
                    #expect(try pieces.first?.value(of: Self.shape()) == ["sender": "Ada", "pages": 2])
                }

                @Test(.timeLimit(.minutes(1))) func `a refusal is rejected and a timeout is unreachable`() async throws {
                    let turn = Language.Model.Turn(entries: [.person("Hello.")])
                    let refusal = await #expect(throws: Language.Model.Error.self) {
                        _ = try await Language.Model.Reply(to: turn, from: Rehearsal(answer: .refusal("unsafe")))
                    }
                    guard case .rejected = refusal?.reason else {
                        Issue.record("expected rejected, got \(String(describing: refusal))")
                        return
                    }
                    let timeout = await #expect(throws: Language.Model.Error.self) {
                        _ = try await Language.Model.Reply(to: turn, from: Rehearsal(answer: .timeout))
                    }
                    #expect(timeout?.reason == .unreachable)
                }

                @Test func `a turn becomes a transcript in order`() throws {
                    let transcript = try Transcript(
                        instructions: "Use the tool.",
                        entries: [
                            .person("The weather?"),
                            .model("Let me look.", uses: Self.uses),
                            .result(.init(id: "a", text: "rain")),
                            .result(.init(id: "b", text: "sun")),
                        ],
                        tools: [.init(Self.tool)]
                    )
                    #expect(transcript.count == 6)
                    guard case .instructions(let instructions) = transcript[0],
                        case .prompt = transcript[1],
                        case .response = transcript[2],
                        case .toolCalls(let calls) = transcript[3],
                        case .toolOutput(let first) = transcript[4],
                        case .toolOutput(let second) = transcript[5]
                    else {
                        Issue.record("unexpected order: \(transcript)")
                        return
                    }
                    #expect(instructions.toolDefinitions.map(\.name) == ["weather"])
                    #expect(calls.map(\.id) == ["a", "b"])
                    #expect([first.id, first.toolName, second.id, second.toolName] == ["a", "weather", "b", "weather"])
                }

                @Test func `a result without its use is rejected`() {
                    #expect(throws: Language.Model.Error.self) {
                        _ = try Transcript(instructions: "", entries: [.result(.init(id: "a", text: "rain"))], tools: [])
                    }
                }

                @Test func `a shape becomes a guide`() throws {
                    let guide = try GenerationSchema(Self.shape()).debugDescription
                    for part in ["sender", "Who sent it", "pages", "minimum", "maximum", "bill", "maxItems", "place", "city"] {
                        #expect(guide.contains(part), "\(part) is missing from \(guide)")
                    }
                }

                @Test func `a bound below every integer gives no guide for integers`() throws {
                    for (bound, count) in [(Int.min, 0), (Int.min + 1024, 1), (0, 1)] {
                        let shape = try JSON_Schema([
                            "type": "integer", "exclusiveMaximum": .number(.init(bound)),
                        ])
                        guard case .object(let object) = shape else {
                            Issue.record("expected an object, got \(shape)")
                            return
                        }
                        #expect(Language.Model.Guide(object).integers.count == count)
                    }
                }

                @Test func `a definition has a name the model on the device takes`() {
                    #expect(Language.Model.Guide.name("#/$defs/place") == "defs.place")
                    #expect(Language.Model.Guide.name("reply.first/last name") == "reply.first-2flast-20name")
                    #expect(Language.Model.Guide.name("reply.first-2flast-20name") == "reply.first-2flast-20name")
                }

                @Test func `a shape that states no kind is rejected`() {
                    #expect(throws: Language.Model.Error.self) { _ = try GenerationSchema(JSON_Schema.boolean(true)) }
                    #expect(throws: Language.Model.Error.self) { _ = try GenerationSchema(JSON_Schema.object(.init())) }
                }

                @Test func `each state of the framework is a state of the contract`() {
                    #expect(Language.Model.Availability(.available) == .available)
                    #expect(Language.Model.Availability(.unavailable(.appleIntelligenceNotEnabled)) == .unavailable(.off))
                    #expect(Language.Model.Availability(.unavailable(.modelNotReady)) == .unavailable(.preparing))
                    #expect(Language.Model.Availability(.unavailable(.deviceNotEligible)) == .unavailable(.ineligible))
                }

                @Test(.timeLimit(.minutes(1))) func `the first availability is the state now`() async {
                    let system = SystemLanguageModel.default
                    var iterator = Language.Model(system).availabilities().makeAsyncIterator()
                    #expect(await iterator.next() == Language.Model.Availability(system.availability))
                }

                @Test(.enabled(if: SystemLanguageModel.default.isAvailable), .timeLimit(.minutes(1)))
                func `the model on the device answers, asks for a tool and holds a shape`() async throws {
                    let model = Language.Model(SystemLanguageModel.default)
                    let reply = try await model(.init(entries: [.person("Reply with the one word: hello")]))
                    #expect(!reply.text.isEmpty)
                    #expect(reply.tokens != nil)

                    let answer = try await model.answer(
                        .init(
                            instructions: "Use the tool to answer.",
                            entries: [.person("What is the weather in Paris?")],
                            tools: [Self.tool]
                        ),
                        rounds: 3,
                        uses: 4,
                        perform: { _ in "17 degrees and rain" }
                    )
                    #expect(answer.text.contains("17"))

                    let value = try await model(
                        .init(entries: [.person("Ada sent a bill of two pages from Paris.")]),
                        shape: Self.shape()
                    )
                    guard case .object = value else {
                        Issue.record("expected an object, got \(value)")
                        return
                    }
                }
            }
        }
    #endif
#endif
