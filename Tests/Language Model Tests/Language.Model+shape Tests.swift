import IETF_RFC_8259
import JSON_Schema
import Language_Model
import Language_Model_Test_Support
import Testing

extension Language.Model {
    @Suite struct `shape Tests` {
        static let turn = Language.Model.Turn(entries: [.person("Who sent this letter?")])

        static func shape() throws -> JSON_Schema {
            try JSON_Schema([
                "type": "object",
                "properties": ["sender": ["type": "string"]],
                "required": .array(.init(["sender"])),
            ])
        }

        @Test(.timeLimit(.minutes(1))) func `a reply that fits the shape is its value, and the turn states the shape`() async throws {
            let script = Language.Model.Script(replies: [.init(text: #"{"sender":"Ada"}"#, tokens: 5)])
            let value = try await script.model(Self.turn, shape: Self.shape())
            #expect(value == ["sender": "Ada"])
            #expect(await script.turns.map(\.shape) == [try Self.shape()])
        }

        @Test(.timeLimit(.minutes(1))) func `a reply that does not fit the shape is unfit, with its failures and tokens`() async throws {
            let script = Language.Model.Script(replies: [.init(text: #"{"sender":7}"#, tokens: 5)])
            let error = await #expect(throws: Language.Model.Error.self) {
                _ = try await script.model(Self.turn, shape: Self.shape())
            }
            guard case .unfit(let failures) = error?.reason else {
                Issue.record("expected unfit, got \(String(describing: error))")
                return
            }
            #expect(!failures.isEmpty)
            #expect(error?.tokens == 5)
        }

        @Test(.timeLimit(.minutes(1))) func `a reply that is not JSON is malformed`() async throws {
            let script = Language.Model.Script(replies: [.init(text: "Ada sent it.")])
            await #expect(throws: Language.Model.Error(.malformed)) {
                _ = try await script.model(Self.turn, shape: Self.shape())
            }
        }

        @Test(.timeLimit(.minutes(1))) func `an empty reply is empty`() async throws {
            let script = Language.Model.Script(replies: [.init(text: "")])
            await #expect(throws: Language.Model.Error(.empty)) {
                _ = try await script.model(Self.turn, shape: Self.shape())
            }
        }

        @Test(.timeLimit(.minutes(1))) func `a shape that points nowhere fails with the shape's error and the tokens spent`()
            async throws
        {
            let shape = try JSON_Schema(["$ref": "#/$defs/letter"])
            let script = Language.Model.Script(replies: [.init(text: #"{"sender":"Ada"}"#, tokens: 5)])
            let error = await #expect(throws: Language.Model.Error.self) {
                _ = try await script.model(Self.turn, shape: shape)
            }
            guard case .shape(.reference) = error?.reason else {
                Issue.record("expected a reference that is not found, got \(String(describing: error))")
                return
            }
            #expect(error?.tokens == 5)
        }

        @Test(.timeLimit(.minutes(1))) func `the answer loop states the shape in every round`() async throws {
            let use = Language.Model.Use(id: "a", name: "lookup", arguments: "{}")
            let script = Language.Model.Script(replies: [
                .init(text: "", uses: [use]),
                .init(text: #"{"sender":"Ada"}"#),
            ])
            var turn = Self.turn
            turn.tools = [.init(name: "lookup", description: "Looks a letter up.")]
            turn.shape = try Self.shape()
            let reply = try await script.model.answer(turn, rounds: 2, uses: 1) { _ in "found" }
            #expect(try reply.value(of: Self.shape()) == ["sender": "Ada"])
            #expect(await script.turns.map(\.shape) == [try Self.shape(), try Self.shape()])
        }
    }
}
