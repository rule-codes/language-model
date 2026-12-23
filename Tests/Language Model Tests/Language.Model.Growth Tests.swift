import Testing

@testable import Language_Model

@Suite struct `Language.Model.Growth Tests` {
    @Test func `each longer text gives what was added`() {
        var growth = Language.Model.Growth()
        #expect(growth.piece(from: "") == nil)
        #expect(growth.piece(from: "Caf") == "Caf")
        #expect(growth.piece(from: "Cafe\u{301}") == "e\u{301}")
        #expect(growth.piece(from: "Cafe\u{301}") == nil)
        #expect(growth.isWhole)
        #expect(growth.rest(of: "Cafe\u{301}!") == "!")
    }

    @Test func `a text that takes back what was given waits until it grows from it again`() {
        var growth = Language.Model.Growth()
        #expect(growth.piece(from: "One") == "One")
        #expect(growth.piece(from: "On") == nil)
        #expect(!growth.isWhole)
        #expect(growth.rest(of: "Two") == nil)
        #expect(growth.piece(from: "One, two") == ", two")
        #expect(growth.isWhole)
    }
}
