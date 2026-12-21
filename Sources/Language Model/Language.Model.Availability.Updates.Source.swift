import Language

extension Language.Model.Availability.Updates {
    enum Source: Sendable {
        case fixed(Language.Model.Availability)

        case stream(AsyncStream<Language.Model.Availability>)
    }
}
