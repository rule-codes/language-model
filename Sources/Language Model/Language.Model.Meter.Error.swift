public import Language

extension Language.Model.Meter {
    public enum Error: Swift.Error, Hashable {
        case day

        case month

        case calendar
    }
}
