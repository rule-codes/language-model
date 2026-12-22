import Language_Model
import Testing

extension Language.Model.Tokens {
    @Suite struct `Tokens Tests` {
        @Test(.timeLimit(.minutes(1))) func `tokens spent add up in place`() {
            var spent = Language.Model.Tokens.zero
            spent += 40
            spent += 2
            #expect(spent == 42)
        }
    }
}
