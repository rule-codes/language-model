public import Language

extension Language.Model {
    public struct Use: Sendable, Hashable {
        public var id: String

        public var name: String

        public var arguments: String

        public init(id: String, name: String, arguments: String) {
            self.id = id
            self.name = name
            self.arguments = arguments
        }
    }
}
