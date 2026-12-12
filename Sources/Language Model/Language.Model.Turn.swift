public import Language

extension Language.Model {
    public struct Turn: Sendable, Hashable {
        public var instructions: String

        public var entries: [Language.Model.Entry]

        public var tools: [Language.Model.Tool]

        public init(
            instructions: String = "",
            entries: [Language.Model.Entry],
            tools: [Language.Model.Tool] = []
        ) {
            self.instructions = instructions
            self.entries = entries
            self.tools = tools
        }
    }
}
