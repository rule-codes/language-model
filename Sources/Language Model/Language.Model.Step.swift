public import Cardinal
public import Language

extension Language.Model {
    public enum Step: Sendable, Hashable {
        case calling(round: Cardinal, tools: Bool)

        case using([Language.Model.Use])

        case answering
    }
}
