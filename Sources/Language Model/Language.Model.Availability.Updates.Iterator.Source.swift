import Language

extension Language.Model.Availability.Updates.Iterator {
    enum Source {
        case fixed(Language.Model.Availability)

        case stream(AsyncStream<Language.Model.Availability>.Iterator)

        case done
    }
}
