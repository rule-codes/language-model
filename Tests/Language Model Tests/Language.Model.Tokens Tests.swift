import Language_Model
import Standard_Library_Extensions_Test_Support
import Testing

extension Language.Model.Tokens {
    @Suite struct `Tokens Tests` {
        @Test(.hang) func `tokens spent add up in place`() {
            var spent = Language.Model.Tokens.zero
            spent += 40
            spent += 2
            #expect(spent == 42)
        }
    }
}
