import Language_Model
import Testing

extension Language.Model.Name {
    @Suite struct `Name Tests` {
        @Test(.timeLimit(.minutes(1))) func `a name written as a literal or from text reads as that text`() {
            let text = "a-model"
            let literal: Language.Model.Name = "a-model"
            let made = Language.Model.Name(text)
            #expect(literal == made)
            #expect("\(made)" == text)
        }
    }
}
