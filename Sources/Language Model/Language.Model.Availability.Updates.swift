public import Language

extension Language.Model.Availability {
    public struct Updates: Sendable {
        let source: Language.Model.Availability.Updates.Source

        public init(_ stream: AsyncStream<Language.Model.Availability>) {
            self.source = .stream(stream)
        }

        init(source: Language.Model.Availability.Updates.Source) {
            self.source = source
        }
    }
}

extension Language.Model.Availability.Updates {
    public static func fixed(_ availability: Language.Model.Availability) -> Self {
        Self(source: .fixed(availability))
    }
}

extension Language.Model.Availability.Updates: AsyncSequence {
    public typealias Element = Language.Model.Availability

    public typealias Failure = Never

    public func makeAsyncIterator() -> Language.Model.Availability.Updates.Iterator {
        switch source {
        case .fixed(let availability):
            Language.Model.Availability.Updates.Iterator(source: .fixed(availability))

        case .stream(let stream):
            Language.Model.Availability.Updates.Iterator(source: .stream(stream.makeAsyncIterator()))
        }
    }
}
