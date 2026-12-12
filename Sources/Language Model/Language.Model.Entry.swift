public import Language

extension Language.Model {
    public enum Entry: Sendable, Hashable {
        case person(String)

        case model(String, uses: [Language.Model.Use] = [])

        case result(Language.Model.Result)
    }
}
