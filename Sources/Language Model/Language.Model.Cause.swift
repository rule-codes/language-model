public import Language

extension Language.Model {
    public enum Cause: Sendable, Hashable {
        case unreachable

        case rejected(String)

        case malformed

        case refused(Language.Model.Meter.Error)

        case empty

        case cancelled
    }
}
