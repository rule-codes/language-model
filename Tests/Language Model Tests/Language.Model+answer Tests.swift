import Cardinal
import Language_Model
import Language_Model_Test_Support
import Testing

extension Language.Model {
    @Suite struct `answer Tests` {
        static let tool = Language.Model.Tool(
            name: "lookup",
            description: "Looks a word up.",
            parameters: [.init(name: "word", description: "The word.")]
        )

        static let turn = Language.Model.Turn(
            instructions: "Answer briefly.",
            entries: [.person("What is a tarn?")],
            tools: [tool]
        )

        static func use(_ id: String) -> Language.Model.Use {
            .init(id: id, name: "lookup", arguments: #"{"word":"\#(id)"}"#)
        }

        actor Log {
            var steps: [Language.Model.Step] = []
            var performed: [String] = []
            func record(_ step: Language.Model.Step) { steps.append(step) }
            func perform(_ use: Language.Model.Use) -> String {
                performed.append(use.id)
                return "result of " + use.id
            }
        }

        @Test(.timeLimit(.minutes(1))) func `the loop stops at the round limit and the last round offers no tools`() async throws {
            let script = Language.Model.Script(replies: [
                .init(text: "", uses: [Self.use("a")], tokens: 10),
                .init(text: "", uses: [Self.use("b")], tokens: 20),
                .init(text: "A mountain lake.", uses: [Self.use("c")], tokens: 30),
            ])
            let log = Log()
            let reply = try await script.model.answer(Self.turn, rounds: 3, uses: 4) { use in
                await log.perform(use)
            }
            #expect(reply == .init(text: "A mountain lake.", tokens: 60))
            let turns = await script.turns
            #expect(turns.count == 3)
            #expect(turns.map(\.tools) == [[Self.tool], [Self.tool], []])
            #expect(turns.allSatisfy { $0.instructions == "Answer briefly." })
            #expect(await log.performed == ["a", "b"])
        }

        @Test(.timeLimit(.minutes(1))) func `each result goes back under its use's id, after the model's entry`() async throws {
            let script = Language.Model.Script(replies: [
                .init(text: "Looking.", uses: [Self.use("a"), Self.use("b")]),
                .init(text: "A mountain lake."),
            ])
            let log = Log()
            _ = try await script.model.answer(Self.turn, rounds: 4, uses: 4) { use in
                await log.perform(use)
            }
            let turns = await script.turns
            #expect(turns.count == 2)
            #expect(
                turns[1].entries == [
                    .person("What is a tarn?"),
                    .model("Looking.", uses: [Self.use("a"), Self.use("b")]),
                    .result(.init(id: "a", text: "result of a")),
                    .result(.init(id: "b", text: "result of b")),
                ]
            )
        }

        @Test(.timeLimit(.minutes(1))) func `a round runs at most the given number of uses, and the entry holds only those`()
            async throws
        {
            let script = Language.Model.Script(replies: [
                .init(text: "", uses: [Self.use("a"), Self.use("b"), Self.use("c")]),
                .init(text: "Done."),
            ])
            let log = Log()
            _ = try await script.model.answer(Self.turn, rounds: 2, uses: 2) { use in
                await log.perform(use)
            }
            #expect(await log.performed == ["a", "b"])
            let entries = await script.turns[1].entries
            #expect(entries[1] == .model("", uses: [Self.use("a"), Self.use("b")]))
            #expect(entries.count == 4)
        }

        @Test(.timeLimit(.minutes(1))) func `a loop of no rounds makes no call and has no answer`() async throws {
            let script = Language.Model.Script(replies: [.init(text: "Done.", tokens: 5)])
            let log = Log()
            await #expect(throws: Language.Model.Error(.empty)) {
                try await script.model.answer(
                    Self.turn,
                    rounds: 0,
                    uses: 1,
                    observe: { step in await log.record(step) },
                    perform: { use in await log.perform(use) }
                )
            }
            #expect(await script.turns.isEmpty)
            #expect(await log.steps.isEmpty)
        }

        @Test(.timeLimit(.minutes(1))) func `a loop that may run no use offers no tools and answers in its first round`()
            async throws
        {
            let script = Language.Model.Script(replies: [
                .init(text: "A mountain lake.", uses: [Self.use("a")], tokens: 5)
            ])
            let log = Log()
            let reply = try await script.model.answer(
                Self.turn,
                rounds: 3,
                uses: 0,
                observe: { step in await log.record(step) },
                perform: { use in await log.perform(use) }
            )
            #expect(reply == .init(text: "A mountain lake.", tokens: 5))
            #expect(await script.turns.map(\.tools) == [[]])
            #expect(await log.steps == [.calling(round: 1, tools: false), .answering])
            #expect(await log.performed.isEmpty)
        }

        @Test(.timeLimit(.minutes(1))) func `the observer hears each step in order`() async throws {
            let script = Language.Model.Script(replies: [
                .init(text: "", uses: [Self.use("a")]),
                .init(text: "Done."),
            ])
            let log = Log()
            _ = try await script.model.answer(
                Self.turn,
                rounds: 3,
                uses: 1,
                observe: { step in await log.record(step) },
                perform: { use in await log.perform(use) }
            )
            #expect(
                await log.steps == [
                    .calling(round: 1, tools: true),
                    .using([Self.use("a")]),
                    .calling(round: 2, tools: true),
                    .answering,
                ]
            )
        }

        @Test(.timeLimit(.minutes(1))) func `an empty last reply fails, with the tokens of every round`() async throws {
            let script = Language.Model.Script(replies: [
                .init(text: "", uses: [Self.use("a")], tokens: 5),
                .init(text: "", tokens: 7),
            ])
            await #expect(throws: Language.Model.Error(.empty, tokens: 12)) {
                try await script.model.answer(Self.turn, rounds: 2, uses: 1) { _ in "" }
            }
        }

        @Test(.timeLimit(.minutes(1))) func `a failing model fails the loop, with the tokens of the rounds before it`()
            async throws
        {
            let script = Language.Model.Script([
                .success(.init(text: "", uses: [Self.use("a")], tokens: 5)),
                .failure(.init(.unreachable, tokens: 3)),
            ])
            await #expect(throws: Language.Model.Error(.unreachable, tokens: 8)) {
                try await script.model.answer(Self.turn, rounds: 4, uses: 1) { _ in "" }
            }
        }

        @Test(.timeLimit(.minutes(1))) func `a cancelled task stops the loop before the next call`() async throws {
            let script = Language.Model.Script(replies: [.init(text: "Done.")])
            let (gate, _) = AsyncStream<Void>.makeStream()
            let task = Task {
                for await _ in gate {}
                return try await script.model.answer(Self.turn, rounds: 2, uses: 1) { _ in "" }
            }
            task.cancel()
            await #expect(throws: Language.Model.Error(.cancelled)) { try await task.value }
            #expect(await script.turns.isEmpty)
        }

        @Test(.timeLimit(.minutes(1))) func `a cancelled task stops the loop before the next use`() async throws {
            let script = Language.Model.Script(replies: [
                .init(text: "", uses: [Self.use("a"), Self.use("b")]),
                .init(text: "Done."),
            ])
            let log = Log()
            let (started, began) = AsyncStream<Void>.makeStream()
            let (gate, _) = AsyncStream<Void>.makeStream()
            let task = Task {
                try await script.model.answer(Self.turn, rounds: 2, uses: 2) { use in
                    began.yield()
                    for await _ in gate {}
                    return await log.perform(use)
                }
            }
            for await _ in started { break }
            task.cancel()
            await #expect(throws: Language.Model.Error(.cancelled)) { try await task.value }
            #expect(await log.performed == ["a"])
            #expect(await script.turns.count == 1)
        }
    }
}
