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

            func availabilities() -> Language.Model.Availability.Updates
        }
    }
}

extension Language.Model.Run.Input: Sendable {}

extension Language.Model {
    public init(
        _ run: @escaping @Sendable (Language.Model.Run.Input) async throws(Language.Model.Error) -> Language.Model.Reply
    ) {
        self.init(run, availabilities: { _ in .fixed(.available) })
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
        precondition(rounds > .zero, "A loop has at least one round.")
        precondition(uses > .zero, "A round runs at least one use.")
        var entries = turn.entries
        var spent: Language.Model.Tokens?
        var round: Cardinal = .one
        while true {
            let last = round == rounds
            guard !Task.isCancelled else { throw Language.Model.Error(.cancelled, tokens: spent) }
            await observe(.calling(round: round, tools: !last))
            let call = Language.Model.Turn(
                instructions: turn.instructions,
                entries: entries,
                tools: last ? [] : turn.tools,
                shape: turn.shape
            )
            let reply: Language.Model.Reply
            do throws(Language.Model.Error) {
                reply = try await self(call)
            } catch {
                throw Language.Model.Error(error.reason, tokens: Self.sum(spent, error.tokens))
            }
            spent = Self.sum(spent, reply.tokens)
            if last || reply.uses.isEmpty {
                guard !reply.text.isEmpty else { throw Language.Model.Error(.empty, tokens: spent) }
                await observe(.answering)
                return Language.Model.Reply(text: reply.text, tokens: spent)
            }
            let ran = Array(reply.uses.prefix(Int(clamping: uses)))
            await observe(.using(ran))
            entries.append(.model(reply.text, uses: ran))
            for use in ran {
                guard !Task.isCancelled else { throw Language.Model.Error(.cancelled, tokens: spent) }
                entries.append(.result(.init(id: use.id, text: await perform(use))))
            }
            round += .one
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
