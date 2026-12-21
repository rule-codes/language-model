public import Language

extension Language.Model.Availability.Updates {
    public struct Iterator {
        var source: Language.Model.Availability.Updates.Iterator.Source
    }
}

extension Language.Model.Availability.Updates.Iterator: AsyncIteratorProtocol {
    public mutating func next() async -> Language.Model.Availability? {
        switch source {
        case .fixed(let availability):
            source = .done
            return availability

        case .stream(var iterator):
            let next = await iterator.next(isolation: #isolation)
            source = .stream(iterator)
            return next

        case .done:
            return nil
        }
    }
}
