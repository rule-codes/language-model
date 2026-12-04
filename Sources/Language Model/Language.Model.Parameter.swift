public import Language

extension Language.Model {
    /// One parameter of a tool.
    public struct Parameter: Sendable, Hashable {
        public var name: String

        /// What the argument means; the model reads it to write the argument.
        public var description: String

        /// Whether every use must give this argument.
        public var required: Bool

        public init(name: String, description: String, required: Bool = true) {
            self.name = name
            self.description = description
            self.required = required
        }
    }
}
