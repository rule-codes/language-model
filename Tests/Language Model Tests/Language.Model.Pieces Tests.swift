import Calendar_Gregorian
import Cardinal
import Language_Model
import Language_Model_Test_Support
import Testing
import Time

@Suite struct `Language.Model.Pieces Tests` {
    typealias Reply = Language.Model.Reply

    static let turn = Language.Model.Turn(entries: [.person("What is a tarn?")])

    static let use = Language.Model.Use(id: "a", name: "lookup", arguments: #"{"word":"tarn"}"#)

    static let pieces = [Reply(text: "Let "), Reply(text: "me look."), Reply(text: "", uses: [use]), Reply(text: "", tokens: 42)]

    static let whole = Reply(text: "Let me look.", uses: [use], tokens: 42)

    static func model(_ pieces: [Reply], failure: Language.Model.Error? = nil) -> Language.Model {
        Language.Model(stream: { _ in .init(pieces, failure: failure) })
    }

    actor Log {
        var pieces: [Reply] = []
        func read(_ piece: Reply) { pieces.append(piece) }
    }

    struct Bill {
        let settled: AsyncStream<Language.Model.Tokens>
        let meter: Language.Model.Meter

        init(refuses: Bool = false) throws {
            let day = try Calendar.Gregorian.Date(year: 2026, month: .december, day: 1)
            let (stream, settle) = AsyncStream<Language.Model.Tokens>.makeStream()
            settled = stream
            meter = Language.Model.Meter(
                reserve: { input throws(Language.Model.Meter.Error) in
                    guard !refuses else { throw .day }
                    return Language.Model.Reservation(tokens: input.tokens, day: day)
                },
                settle: { input in settle.yield(input.used) }
            )
        }

        func first() async -> Language.Model.Tokens? {
            for await used in settled { return used }
            return nil
        }
    }

    @Test func `the pieces come in order and joined they are the reply`() async throws {
        let model = Self.model(Self.pieces)
        var read: [Reply] = []
        for try await piece in model.stream(Self.turn) { read.append(piece) }
        #expect(read == Self.pieces)
        #expect(try await model.stream(Self.turn).reply() == Self.whole)
        #expect(try await model(Self.turn) == Self.whole)
    }

    @Test func `a model that cannot stream gives its reply as one piece`() async throws {
        let script = Language.Model.Script(replies: [Self.whole])
        var read: [Reply] = []
        for try await piece in script.model.stream(Self.turn) { read.append(piece) }
        #expect(read == [Self.whole])
        #expect(await script.turns == [Self.turn])
    }

    @Test func `an error at the start or in the middle carries the tokens spent`() async throws {
        let start = Self.model([], failure: .init(.rejected("busy"), tokens: 3))
        await #expect(throws: Language.Model.Error(.rejected("busy"), tokens: 3)) { try await start(Self.turn) }
        let middle = Self.model([Reply(text: "Let "), Reply(text: "", tokens: 5)], failure: .init(.unreachable))
        let log = Log()
        await #expect(throws: Language.Model.Error(.unreachable, tokens: 5)) {
            try await middle.stream(Self.turn).reply { await log.read($0) }
        }
        #expect(await log.pieces.count == 2)
    }

    @Test func `the laws hold for models of every kind`() async {
        let models = [
            Self.model(Self.pieces), Self.model([]), Self.model(Self.pieces, failure: .init(.unreachable, tokens: 7)),
            Language.Model { _ throws(Language.Model.Error) in Self.whole },
            Language.Model { _ throws(Language.Model.Error) in throw .init(.malformed, tokens: 2) },
        ]
        for model in models {
            #expect(await Language.Model.Laws.agreement(model, Self.turn))
            #expect(await Language.Model.Laws.tokens(model, Self.turn))
            #expect(await Language.Model.Laws.end(model, Self.turn))
        }
    }

    @Test func `the laws notice a model that breaks them`() async {
        let split = Language.Model(
            { _ throws(Language.Model.Error) in Self.whole },
            stream: { _ in .init([Reply(text: "Other.")]) },
            availabilities: { _ in .fixed(.available) }
        )
        #expect(await !Language.Model.Laws.agreement(split, Self.turn))
        let early = Self.model([Reply(text: "a", tokens: 1), Reply(text: "b")])
        #expect(await !Language.Model.Laws.tokens(early, Self.turn))
    }

    @Test func `a cancelled reader gets the error of a cancelled call`() async throws {
        let (gate, _) = AsyncStream<Void>.makeStream()
        let task = Task {
            var pieces = Self.model(Self.pieces).stream(Self.turn).makeAsyncIterator()
            let first = try await pieces.next()
            for await _ in gate {}
            #expect(first == Self.pieces[0])
            return try await pieces.next()
        }
        task.cancel()
        await #expect(throws: Language.Model.Error(.cancelled)) { try await task.value }
    }

    @Test func `a source that just ends when its reader is cancelled is no whole reply`() async throws {
        let (gate, _) = AsyncStream<Void>.makeStream()
        let (started, began) = AsyncStream<Void>.makeStream()
        let model = Language.Model(stream: { _ in
            Language.Model.Pieces {
                { () async throws(Language.Model.Error) -> Reply? in
                    began.yield()
                    for await _ in gate {}
                    return nil
                }
            }
        })
        let task = Task { try await model(Self.turn) }
        for await _ in started { break }
        task.cancel()
        await #expect(throws: Language.Model.Error(.cancelled)) { try await task.value }
    }

    @Test func `a stream read to its end or to its error settles like the finished form`() async throws {
        let cases: [(Language.Model, Language.Model.Tokens)] = [
            (Self.model(Self.pieces), 42), (Self.model([Reply(text: "Hi.")]), 100),
            (Self.model([Reply(text: "Hi.")], failure: .init(.unreachable, tokens: 7)), 7),
            (Self.model([], failure: .init(.unreachable)), 100),
        ]
        for (model, tokens) in cases {
            for streamed in [true, false] {
                let bill = try Bill()
                let metered = model.metered(by: bill.meter) { _ in 100 }
                do throws(Language.Model.Error) {
                    _ = streamed ? try await metered.stream(Self.turn).reply() : try await metered(Self.turn)
                } catch {}
                #expect(await bill.first() == tokens)
            }
        }
    }

    @Test func `a reader that stops early is counted with the tokens it saw, or else the bound`() async throws {
        let day = try Calendar.Gregorian.Date(year: 2026, month: .december, day: 1)
        for (count, tokens) in [(1, 100), (4, 42)] as [(Int, Language.Model.Tokens)] {
            let memory = Language.Model.Meter.Memory(
                allowance: .init(day: 1000, month: 1000),
                rule: .init { _ in .utc },
                now: { Time.Instant(secondsSinceUnixEpoch: 1_796_119_200) }
            )
            let metered = Self.model(Self.pieces).metered(by: memory.meter) { _ in 100 }
            var read = 0
            for try await _ in metered.stream(Self.turn) {
                read += 1
                if read == count { break }
            }
            #expect(await memory.count(day: day) == tokens)
        }
    }

    @Test func `a refused reservation gives no piece`() async throws {
        let bill = try Bill(refuses: true)
        let script = Language.Model.Script(replies: [Self.whole])
        let metered = script.model.metered(by: bill.meter) { _ in 100 }
        await #expect(throws: Language.Model.Error(.refused(.day))) { try await metered.stream(Self.turn).reply() }
        #expect(await script.turns.isEmpty)
    }

    @Test func `the loop with tools passes on the pieces of every round`() async throws {
        let model = Language.Model(stream: { input in
            input.turn.entries.count == 1 ? .init(Self.pieces) : .init([Reply(text: "A mountain "), Reply(text: "lake.", tokens: 8)])
        })
        var turn = Self.turn
        turn.tools = [.init(name: "lookup", description: "Looks a word up.")]
        let log = Log()
        let reply = try await model.answer(turn, rounds: 3, uses: 1, read: { await log.read($0) }, perform: { _ in "A lake." })
        #expect(reply == Reply(text: "A mountain lake.", tokens: 50))
        #expect(await log.pieces == Self.pieces + [Reply(text: "A mountain "), Reply(text: "lake.", tokens: 8)])
    }
}
