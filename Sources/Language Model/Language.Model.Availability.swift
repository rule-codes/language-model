public import Language

extension Language.Model {
    public enum Availability: Sendable, Hashable {
        case available

        case unavailable(Language.Model.Availability.Reason)
    }
}
