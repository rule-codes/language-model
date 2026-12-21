public import Language_Model

extension Language.Model {
    public actor Script {
        let answers: [Swift.Result<Language.Model.Reply, Language.Model.Error>]

        nonisolated let updates: AsyncStream<Language.Model.Availability>

        nonisolated let changes: AsyncStream<Language.Model.Availability>.Continuation

        public private(set) var turns: [Language.Model.Turn] = []

        public private(set) var availability: Language.Model.Availability

        public init(
            _ answers: [Swift.Result<Language.Model.Reply, Language.Model.Error>],
            availability: Language.Model.Availability = .available
        ) {
            self.answers = answers
            self.availability = availability
            (updates, changes) = AsyncStream.makeStream(bufferingPolicy: .unbounded)
            changes.yield(availability)
        }

        public init(
            replies: [Language.Model.Reply],
            availability: Language.Model.Availability = .available
        ) {
            self.init(replies.map { .success($0) }, availability: availability)
        }
    }
}

extension Language.Model.Script {
    nonisolated public var model: Language.Model {
        Language.Model(
            { input throws(Language.Model.Error) in try await self.answer(input.turn) },
            availabilities: { _ in .init(self.updates) }
        )
    }

    public func change(to availability: Language.Model.Availability) {
        guard availability != self.availability else { return }
        self.availability = availability
        changes.yield(availability)
    }

    func answer(_ turn: Language.Model.Turn) throws(Language.Model.Error) -> Language.Model.Reply {
        defer { turns.append(turn) }
        guard turns.count < answers.count else { throw Language.Model.Error(.malformed) }
        return try answers[turns.count].get()
    }
}
