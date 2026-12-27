public import Cardinal
public import IETF_RFC_8259
public import Interface
public import JSON_Schema
public import Language

extension Language {
    @Interface
    public struct Model: Language.Model.Interface, Sendable {
        public protocol Interface {
            func callAsFunction(
                _ turn: Language.Model.Turn
            ) async throws(Language.Model.Error) -> Language.Model.Reply

            func stream(_ turn: Language.Model.Turn) -> Language.Model.Pieces

            func availabilities() -> Language.Model.Availability.Updates
        }
    }
}

extension Language.Model.Run.Input: Sendable {}
extension Language.Model.Stream.Input: Sendable {}

extension Language.Model {
    public init(
        _ run: @escaping @Sendable (Language.Model.Run.Input) async throws(Language.Model.Error) -> Language.Model.Reply
    ) {
        self.init(run, availabilities: { _ in .fixed(.available) })
    }

    public init(
        _ run: @escaping @Sendable (Language.Model.Run.Input) async throws(Language.Model.Error) -> Language.Model.Reply,
        availabilities: @escaping @Sendable (Language.Model.Availabilities.Input) -> Language.Model.Availability.Updates
    ) {
        self.init(
            run,
            stream: { input in
                Language.Model.Pieces.one { () async throws(Language.Model.Error) -> Language.Model.Reply in
                    try await run(.init(input.turn))
                }
            },
            availabilities: availabilities
        )
    }

    public init(
        stream: @escaping @Sendable (Language.Model.Stream.Input) -> Language.Model.Pieces,
        availabilities: @escaping @Sendable (Language.Model.Availabilities.Input) -> Language.Model.Availability.Updates = { _ in
            .fixed(.available)
        }
    ) {
        self.init(
            { input throws(Language.Model.Error) in try await stream(.init(input.turn)).reply() },
            stream: stream,
            availabilities: availabilities
        )
    }
}

extension Language.Model {
    public func answer(
        _ turn: Language.Model.Turn,
        rounds: Cardinal,
        uses: Cardinal,
        observe: (Language.Model.Step) async -> Void = { _ in },
        perform: (Language.Model.Use) async -> String
    ) async throws(Language.Model.Error) -> Language.Model.Reply {
        try await Self.answer(
            turn,
            rounds: rounds,
            uses: uses,
            call: { turn throws(Language.Model.Error) in try await self(turn) },
            observe: observe,
            perform: perform
        )
    }

    public func answer(
        _ turn: Language.Model.Turn,
        rounds: Cardinal,
        uses: Cardinal,
        observe: (Language.Model.Step) async -> Void = { _ in },
        read: (Language.Model.Reply) async -> Void,
        perform: (Language.Model.Use) async -> String
    ) async throws(Language.Model.Error) -> Language.Model.Reply {
        try await Self.answer(
            turn,
            rounds: rounds,
            uses: uses,
            call: { turn throws(Language.Model.Error) in try await stream(turn).reply(read: read) },
            observe: observe,
            perform: perform
        )
    }

    static func answer(
        _ turn: Language.Model.Turn,
        rounds: Cardinal,
        uses: Cardinal,
        call: (Language.Model.Turn) async throws(Language.Model.Error) -> Language.Model.Reply,
        observe: (Language.Model.Step) async -> Void,
        perform: (Language.Model.Use) async -> String
    ) async throws(Language.Model.Error) -> Language.Model.Reply {
        var entries = turn.entries
        var spent: Language.Model.Tokens?
        var round: Cardinal = .one
        while true {
            let last = round == rounds || uses == .zero
            if let cause = stop(before: round, of: rounds) { throw Language.Model.Error(cause, tokens: spent) }
            await observe(.calling(round: round, tools: !last))
            let reply = try await reply(to: turn, entries: entries, tools: !last, spent: spent, call: call)
            spent = sum(spent, reply.tokens)
            if last || reply.uses.isEmpty {
                guard !reply.text.isEmpty else { throw Language.Model.Error(.empty, tokens: spent) }
                await observe(.answering)
                return Language.Model.Reply(text: reply.text, tokens: spent)
            }
            let ran = Array(reply.uses.prefix(uses))
            await observe(.using(ran))
            entries.append(.model(reply.text, uses: ran))
            try await run(ran, into: &entries, spent: spent, perform: perform)
            round = round.add.saturating(.one)
        }
    }

    static func stop(before round: Cardinal, of rounds: Cardinal) -> Language.Model.Cause? {
        if round > rounds { return .empty }
        return Task.isCancelled ? .cancelled : nil
    }

    static func reply(
        to turn: Language.Model.Turn,
        entries: [Language.Model.Entry],
        tools: Bool,
        spent: Language.Model.Tokens?,
        call: (Language.Model.Turn) async throws(Language.Model.Error) -> Language.Model.Reply
    ) async throws(Language.Model.Error) -> Language.Model.Reply {
        var asked = turn
        asked.entries = entries
        if !tools { asked.tools = [] }
        do throws(Language.Model.Error) {
            return try await call(asked)
        } catch {
            throw Language.Model.Error(error.reason, tokens: sum(spent, error.tokens))
        }
    }

    static func run(
        _ uses: [Language.Model.Use],
        into entries: inout [Language.Model.Entry],
        spent: Language.Model.Tokens?,
        perform: (Language.Model.Use) async -> String
    ) async throws(Language.Model.Error) {
        for use in uses {
            guard !Task.isCancelled else { throw Language.Model.Error(.cancelled, tokens: spent) }
            entries.append(.result(.init(id: use.id, text: await perform(use))))
        }
    }

    static func sum(
        _ lhs: Language.Model.Tokens?,
        _ rhs: Language.Model.Tokens?
    ) -> Language.Model
        .Tokens?
    {
        switch (lhs, rhs) {
        case (nil, nil): nil
        case (let one?, nil), (nil, let one?): one
        case (let lhs?, let rhs?): lhs + rhs
        }
    }
}

extension Language.Model {
    public func metered(
        by meter: Language.Model.Meter,
        bound: @escaping @Sendable (Language.Model.Turn) -> Language.Model.Tokens
    ) -> Language.Model {
        Language.Model(
            { input throws(Language.Model.Error) in
                let reservation: Language.Model.Reservation
                do throws(Language.Model.Meter.Error) {
                    reservation = try await meter.reserve(bound(input.turn))
                } catch {
                    throw Language.Model.Error(.refused(error))
                }
                do throws(Language.Model.Error) {
                    let reply = try await self(input.turn)
                    await meter.settle(reservation, used: reply.tokens ?? reservation.tokens)
                    return reply
                } catch {
                    await meter.settle(reservation, used: error.tokens ?? reservation.tokens)
                    throw error
                }
            },
            stream: { input in self.stream(input.turn).metered(by: meter, bound: { bound(input.turn) }) },
            availabilities: { _ in self.availabilities() }
        )
    }
}

extension Language.Model {
    public func callAsFunction(
        _ turn: Language.Model.Turn,
        shape: JSON_Schema
    ) async throws(Language.Model.Error) -> IETF.RFC.`8259`.Value {
        var shaped = turn
        shaped.shape = shape
        return try await self(shaped).value(of: shape)
    }
}
