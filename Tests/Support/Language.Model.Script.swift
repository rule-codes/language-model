public import Language
public import Language_Model

extension Language.Model {
    /// A model that answers from a script, for tests: the n-th call gets the n-th answer, and every turn it
    /// was called with is kept, in order. A call past the end of the script fails with `.malformed`.
    public actor Script {
        let answers: [Swift.Result<Language.Model.Reply, Language.Model.Error>]

        /// The turns the model was called with, in order.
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
    /// The model contract over this script.
    nonisolated public var model: Language.Model {
        Language.Model { input throws(Language.Model.Error) in try await self.answer(input.turn) }
    }

    func answer(_ turn: Language.Model.Turn) throws(Language.Model.Error) -> Language.Model.Reply {
        defer { turns.append(turn) }
        guard turns.count < answers.count else { throw Language.Model.Error(.malformed) }
        return try answers[turns.count].get()
    }
}
