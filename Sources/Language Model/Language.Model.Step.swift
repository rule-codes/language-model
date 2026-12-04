public import Cardinal
public import Language

extension Language.Model {
    /// A step of `answer(_:rounds:uses:observe:perform:)`, as the observer is told of it.
    public enum Step: Sendable, Hashable {
        /// The loop calls the model, in this round, counted from 1; `tools` is false in the last round.
        case calling(round: Cardinal, tools: Bool)

        /// The loop runs these tool uses, in order.
        case using([Language.Model.Use])

        /// The model's reply is the answer, and the loop returns it.
        case answering
    }
}
