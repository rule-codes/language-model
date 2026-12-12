public import Language

extension Language.Model {
    public struct Tool: Sendable, Hashable {
        public var name: String

        public var description: String

        public var parameters: [Language.Model.Parameter]

        public init(name: String, description: String, parameters: [Language.Model.Parameter] = []) {
            self.name = name
            self.description = description
            self.parameters = parameters
        }
    }
}
