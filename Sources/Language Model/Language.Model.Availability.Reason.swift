public import Language

extension Language.Model.Availability {
    public enum Reason: Sendable, Hashable {
        case off

        case preparing

        case ineligible
    }
}
