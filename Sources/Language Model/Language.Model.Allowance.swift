public import Language

extension Language.Model {
    public struct Allowance: Sendable, Hashable {
        public var day: Language.Model.Tokens
        public var month: Language.Model.Tokens

        public init(day: Language.Model.Tokens, month: Language.Model.Tokens) {
            self.day = day
            self.month = month
        }
    }
}
