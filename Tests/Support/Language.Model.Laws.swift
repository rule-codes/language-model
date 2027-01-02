public import Language_Model

extension Language.Model {
    public enum Laws {}
}

extension Language.Model.Laws {
    public static func agreement(_ model: Language.Model, _ turn: Language.Model.Turn) async -> Bool {
        let finished = await outcome { () throws(Language.Model.Error) in try await model(turn) }
        let streamed = await outcome { () throws(Language.Model.Error) in try await model.stream(turn).reply() }
        return finished == streamed
    }

    public static func tokens(_ model: Language.Model, _ turn: Language.Model.Turn) async -> Bool {
        var pieces = model.stream(turn).makeAsyncIterator()
        var ended = false
        do throws(Language.Model.Error) {
            while let piece = try await pieces.next() {
                guard !ended else { return false }
                ended = piece.tokens != nil
            }
        } catch { return true }
        return true
    }

    public static func end(_ model: Language.Model, _ turn: Language.Model.Turn) async -> Bool {
        var pieces = model.stream(turn).makeAsyncIterator()
        do throws(Language.Model.Error) {
            while try await pieces.next() != nil {}
        } catch {}
        do throws(Language.Model.Error) { return try await pieces.next() == nil } catch { return false }
    }

    private static func outcome(
        _ call: () async throws(Language.Model.Error) -> Language.Model.Reply
    ) async -> Swift.Result<Language.Model.Reply, Language.Model.Error> {
        do throws(Language.Model.Error) { return .success(try await call()) } catch { return .failure(error) }
    }
}

extension Language.Model.Laws {
    public static func refund(_ meter: Language.Model.Meter, _ tokens: Language.Model.Tokens) async -> Bool {
        do throws(Language.Model.Meter.Error) {
            let first = try await meter.reserve(tokens)
            await meter.settle(first, used: .zero)
            let second = try await meter.reserve(tokens)
            await meter.settle(second, used: .zero)
            return first.tokens == tokens && second.tokens == tokens
        } catch {
            return false
        }
    }
}
