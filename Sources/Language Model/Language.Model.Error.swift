extension Language.Model {
    /// Why a call to the model gave no reply, and the tokens it used when they are known.
    public struct Error: Swift.Error, Sendable, Hashable {
        public var reason: Language.Model.Error.Reason

        /// The tokens the call used before it failed, when they are known.
        public var tokens: Language.Model.Tokens?

        public init(_ reason: Language.Model.Error.Reason, tokens: Language.Model.Tokens? = nil) {
            self.reason = reason
            self.tokens = tokens
        }
    }
}

extension Language.Model.Error {
    public enum Reason: Sendable, Hashable {
        /// The model could not be reached, or the connection broke before the reply was whole.
        case unreachable

        /// The model's service refused the call; the text is what it said.
        case rejected(String)

        /// The answer is not a reply in the format the model speaks.
        case malformed

        /// The meter refused the call before it was made.
        case refused(Language.Model.Meter.Refusal)

        /// The reply that had to be the answer has no text.
        case empty

        /// The task that made the call was cancelled.
        case cancelled
    }
}
