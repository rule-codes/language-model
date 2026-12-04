public import Language

extension Language.Model {
    /// One use of a tool that the model asks for.
    public struct Use: Sendable, Hashable {
        /// The use's id; the result of the use repeats it.
        public var id: String

        /// The name of the tool.
        public var name: String

        /// The arguments as the model wrote them: a JSON object as text, which the model may have written wrongly.
        public var arguments: String

        public init(id: String, name: String, arguments: String) {
            self.id = id
            self.name = name
            self.arguments = arguments
        }
    }
}
