public import Language

extension Language.Model {
    public struct Parameter: Sendable, Hashable {
        public var name: String

        public var description: String

        public var required: Bool

        public init(name: String, description: String, required: Bool = true) {
            self.name = name
            self.description = description
            self.required = required
        }
    }
}
