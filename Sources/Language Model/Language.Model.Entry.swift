public import Language

extension Language.Model {
    /// One entry of a conversation.
    public enum Entry: Sendable, Hashable {
        /// What the person said.
        case person(String)

        /// What the model said, and the tool uses it asked for, in order.
        case model(String, uses: [Language.Model.Use] = [])

        /// The result of one tool use.
        case result(Language.Model.Result)
    }
}
