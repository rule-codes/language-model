public import Language

extension Language.Model {
    /// A tool the model may ask to use: a name, what it does, and the parameters it takes.
    public struct Tool: Sendable, Hashable {
        /// The name the model uses to ask for the tool.
        public var name: String

        /// What the tool does; the model reads it to decide when to use the tool.
        public var description: String

        /// The parameters, in order. Each argument is text.
        public var parameters: [Language.Model.Parameter]

        public init(name: String, description: String, parameters: [Language.Model.Parameter] = []) {
            self.name = name
            self.description = description
            self.parameters = parameters
        }
    }
}
