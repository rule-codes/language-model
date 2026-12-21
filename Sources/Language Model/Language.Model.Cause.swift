public import JSON_Schema
public import Language

extension Language.Model {
    public enum Cause: Sendable, Hashable {
        case unreachable

        case rejected(String)

        case malformed

        case refused(Language.Model.Meter.Error)

        case empty

        case unfit([JSON_Schema::JSON_Schema.Failure])

        case shape(JSON_Schema::JSON_Schema.Error)

        case cancelled
    }
}
