public import Language_Model

extension Language.Model {
    public actor Script {
        let answers: [Swift.Result<Language.Model.Reply, Language.Model.Error>]

        public private(set) var turns: [Language.Model.Turn] = []

        public init(_ answers: [Swift.Result<Language.Model.Reply, Language.Model.Error>]) {
            self.answers = answers
        }

        public init(replies: [Language.Model.Reply]) {
            self.init(replies.map { .success($0) })
        }
    }
}

extension Language.Model.Script {
    nonisolated public var model: Language.Model {
        Language.Model { input throws(Language.Model.Error) in try await self.answer(input.turn) }
    }

    func answer(_ turn: Language.Model.Turn) throws(Language.Model.Error) -> Language.Model.Reply {
        defer { turns.append(turn) }
        guard turns.count < answers.count else { throw Language.Model.Error(.malformed) }
        return try answers[turns.count].get()
    }
}
