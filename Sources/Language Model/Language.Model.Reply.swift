public import Language

extension Language.Model {
    /// What the model replies to a turn.
    public struct Reply: Sendable, Hashable {
        /// The text; empty when the model only asks for tool uses.
        public var text: String

        /// The tool uses the model asks for, in order.
        public var uses: [Language.Model.Use]

        /// The tokens the call used, when the model reports them.
        public var tokens: Language.Model.Tokens?

        public init(
            text: String,
            uses: [Language.Model.Use] = [],
            tokens: Language.Model.Tokens? = nil
        ) {
            self.text = text
            self.uses = uses
            self.tokens = tokens
        }
    }
}
