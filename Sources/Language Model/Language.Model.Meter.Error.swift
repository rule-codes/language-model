public import Language

extension Language.Model.Meter {
    public enum Error: Swift.Error, Sendable, Hashable {
        case day

        case month

        case calendar
    }
}
