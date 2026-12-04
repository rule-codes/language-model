public import Language

extension Language.Model {
    /// Why a call to the model gave no reply, and the tokens it used when they are known.
    public struct Error: Swift.Error, Sendable, Hashable {
        /// Why the call gave no reply.
        public var reason: Language.Model.Cause

        /// The tokens the call used before it failed, when they are known.
        public var tokens: Language.Model.Tokens?

        public init(_ reason: Language.Model.Cause, tokens: Language.Model.Tokens? = nil) {
            self.reason = reason
            self.tokens = tokens
        }
    }
}
