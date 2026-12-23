internal import Byte
public import IETF_RFC_8259
public import JSON_Schema
public import Language

extension Language.Model {
    public struct Reply: Sendable, Hashable {
        public var text: String

        public var uses: [Language.Model.Use]

        public var tokens: Language.Model.Tokens?

        public init(
            text: String,
            uses: [Language.Model.Use] = [],
            tokens: Language.Model.Tokens? = nil
        ) {
            self.text = text
            self.uses = uses
            self.tokens = tokens
        }
    }
}

extension Language.Model.Reply {
    public mutating func append(_ piece: Self) {
        text += piece.text
        uses += piece.uses
        tokens = Language.Model.sum(tokens, piece.tokens)
    }
}

extension Language.Model.Reply {
    public func value(of shape: JSON_Schema) throws(Language.Model.Error) -> IETF.RFC.`8259`.Value {
        guard !text.isEmpty else { throw Language.Model.Error(.empty, tokens: tokens) }
        let value: IETF.RFC.`8259`.Value
        do throws(IETF.RFC.`8259`.Error) {
            value = try text.utf8.span.bytes { bytes throws(IETF.RFC.`8259`.Error) in
                try IETF.RFC.`8259`.Decode.parse(bytes)
            }
        } catch {
            throw Language.Model.Error(.malformed, tokens: tokens)
        }
        let failures: [JSON_Schema::JSON_Schema.Failure]
        do throws(JSON_Schema::JSON_Schema.Error) {
            failures = try shape.validate(value)
        } catch {
            throw Language.Model.Error(.shape(error), tokens: tokens)
        }
        guard failures.isEmpty else { throw Language.Model.Error(.unfit(failures), tokens: tokens) }
        return value
    }
}
