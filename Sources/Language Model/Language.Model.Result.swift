public import Language

extension Language.Model {
    /// The result of one tool use, as text for the model to read.
    public struct Result: Sendable, Hashable {
        /// The id of the use this is the result of.
        public var id: String

        public var text: String

        public init(id: String, text: String) {
            self.id = id
            self.text = text
        }
    }
}
