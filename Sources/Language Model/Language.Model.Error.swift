public import Language

extension Language.Model {
    public struct Error: Swift.Error, Sendable, Hashable {
        public var reason: Language.Model.Cause

        public var tokens: Language.Model.Tokens?

        public init(_ reason: Language.Model.Cause, tokens: Language.Model.Tokens? = nil) {
            self.reason = reason
            self.tokens = tokens
        }
    }
}
