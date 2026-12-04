public import Language

extension Language.Model {
    /// One call to the model: the instructions, the conversation so far, and the tools the model may use.
    public struct Turn: Sendable, Hashable {
        /// What the model is told before the conversation; empty when there is nothing to tell.
        public var instructions: String

        /// The conversation so far, in order.
        public var entries: [Language.Model.Entry]

        /// The tools the model may ask to use in its reply; empty when it may use none.
        public var tools: [Language.Model.Tool]

        public init(
            instructions: String = "",
            entries: [Language.Model.Entry],
            tools: [Language.Model.Tool] = []
        ) {
            self.instructions = instructions
            self.entries = entries
            self.tools = tools
        }
    }
}
