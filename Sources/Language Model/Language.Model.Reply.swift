public import Language

extension Language.Model {
    public struct Reply: Sendable, Hashable {
        public var text: String

        public var uses: [Language.Model.Use]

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
