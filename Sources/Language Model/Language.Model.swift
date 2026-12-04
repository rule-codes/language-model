public import Cardinal
public import Interface
public import Language

extension Language {
    /// What a program needs from a language model, independent of any vendor: complete a turn, get a reply.
    ///
    /// A model is a value. A test builds one from a closure; an adapter builds one over a wire format.
    ///
    /// ```swift
    /// let model = Language.Model { input throws(Language.Model.Error) in
    ///     Language.Model.Reply(text: "Hello, " + input.turn.entries.count.description)
    /// }
    /// let reply = try await model(turn)
    /// ```
    @Interface
    public struct Model: Language.Model.Interface, Sendable {
        public protocol Interface {
            /// Completes `turn`: the model reads the instructions, the entries and the tools, and replies.
            func callAsFunction(
                _ turn: Language.Model.Turn
            ) async throws(Language.Model.Error) -> Language.Model.Reply
        }
    }
}

extension Language.Model.Run.Input: Sendable {}

extension Language.Model {
    /// Answers `turn`, using its tools: calls the model, runs the tool uses the reply asks for, appends the
    /// results as entries, and calls again, for at most `rounds` calls.
    ///
    /// - Each round runs at most `uses` of the uses the reply asks for, the first ones; the model's entry
    ///   holds only the uses that ran, so every use in the conversation has its result, under its id.
    /// - The last round offers no tools, so the model must answer.
    /// - The answer is the first reply that asks for no use, or the reply of the last round. Its tokens are
    ///   the sum of every round's reported tokens, or nil when no round reported any.
    /// - The observer hears each step before it happens.
    ///
    /// - Throws: the model's failure, with the tokens of the rounds before it added; `.empty` when the answer
    ///   has no text; `.cancelled` when the task is cancelled, checked before every call and every use.
    /// - Precondition: `rounds` and `uses` are at least 1.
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
                tools: last ? [] : turn.tools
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
    /// This model, metered: every call reserves `bound(turn)` on `meter` first, and settles after.
    ///
    /// A call that the meter refuses is not made, and fails with `.refused`. A call that replies settles
    /// with the reply's tokens; a call that fails settles with the failure's tokens. When the model does
    /// not report them, the call settles with the bound it reserved, the estimate that never undercounts.
    public func metered(
        by meter: Language.Model.Meter,
        bound: @escaping @Sendable (Language.Model.Turn) -> Language.Model.Tokens
    ) -> Language.Model {
        Language.Model { input throws(Language.Model.Error) in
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
        }
    }
}
