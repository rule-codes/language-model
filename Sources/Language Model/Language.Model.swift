public import Interface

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
