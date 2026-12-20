public import Language

extension Language.Model {
    public struct Name: Sendable, Hashable {
        public var text: String

        public init(_ text: String) {
            self.text = text
        }
    }
}

extension Language.Model.Name: ExpressibleByStringLiteral {
    public init(stringLiteral value: String) {
        self.init(value)
    }
}

extension Language.Model.Name: CustomStringConvertible {
    public var description: String { text }
}
