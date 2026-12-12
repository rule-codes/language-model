public import Language

extension Language.Model {
    public struct Result: Sendable, Hashable {
        public var id: String

        public var text: String

        public init(id: String, text: String) {
            self.id = id
            self.text = text
        }
    }
}
