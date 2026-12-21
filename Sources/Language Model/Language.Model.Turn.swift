public import JSON_Schema
public import Language

extension Language.Model {
    public struct Turn: Sendable, Hashable {
        public var instructions: String

        public var entries: [Language.Model.Entry]

        public var tools: [Language.Model.Tool]

        public var shape: JSON_Schema?

        public init(
            instructions: String = "",
            entries: [Language.Model.Entry],
            tools: [Language.Model.Tool] = [],
            shape: JSON_Schema? = nil
        ) {
            self.instructions = instructions
            self.entries = entries
            self.tools = tools
            self.shape = shape
        }
    }
}
