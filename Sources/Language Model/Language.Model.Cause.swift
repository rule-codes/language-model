public import Language

extension Language.Model {
    /// Why a call to the model gave no reply.
    public enum Cause: Sendable, Hashable {
        /// The model could not be reached, or the connection broke before the reply was whole.
        case unreachable

        /// The model's service refused the call; the text is what it said.
        case rejected(String)

        /// The answer is not a reply in the format the model speaks.
        case malformed

        /// The meter refused the call before it was made.
        case refused(Language.Model.Meter.Error)

        /// The reply that had to be the answer has no text.
        case empty

        /// The task that made the call was cancelled.
        case cancelled
    }
}
