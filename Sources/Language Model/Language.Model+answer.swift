public import Cardinal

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
        perform: (Language.Model.Tool.Use) async -> String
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
            let ran = Array(reply.uses.prefix(Int(clamping: uses.rawValue)))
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
