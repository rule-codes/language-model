public import Language

extension Language.Model {
    public struct Pieces: Sendable {
        let start: @Sendable () -> Next

        init(start: @escaping @Sendable () -> Next) {
            self.start = start
        }
    }
}

extension Language.Model.Pieces {
    public typealias Next = () async throws(Language.Model.Error) -> Language.Model.Reply?

    public init(_ start: @escaping @Sendable () -> Next) {
        self.init(start: {
            let next = start()
            return { () async throws(Language.Model.Error) -> Language.Model.Reply? in
                guard !Task.isCancelled else { throw Language.Model.Error(.cancelled) }
                let piece = try await next()
                guard piece != nil || !Task.isCancelled else { throw Language.Model.Error(.cancelled) }
                return piece
            }
        })
    }

    public init(_ pieces: [Language.Model.Reply], failure: Language.Model.Error? = nil) {
        self.init({
            var rest = pieces[...]
            return { () async throws(Language.Model.Error) -> Language.Model.Reply? in
                if let piece = rest.popFirst() { return piece }
                if let failure { throw failure }
                return nil
            }
        })
    }

    public static func one(
        _ reply: @escaping @Sendable () async throws(Language.Model.Error) -> Language.Model.Reply
    ) -> Self {
        Self({
            var given = false
            return { () async throws(Language.Model.Error) -> Language.Model.Reply? in
                guard !given else { return nil }
                given = true
                return try await reply()
            }
        })
    }
}

extension Language.Model.Pieces: AsyncSequence {
    public typealias Element = Language.Model.Reply

    public typealias Failure = Language.Model.Error

    public func makeAsyncIterator() -> Language.Model.Pieces.Iterator {
        Language.Model.Pieces.Iterator(start())
    }
}

extension Language.Model.Pieces {
    public func reply(
        read: (Language.Model.Reply) async -> Void = { _ in }
    ) async throws(Language.Model.Error) -> Language.Model.Reply {
        var reply = Language.Model.Reply(text: "")
        var pieces = makeAsyncIterator()
        do throws(Language.Model.Error) {
            while let piece = try await pieces.next() {
                reply.append(piece)
                await read(piece)
            }
        } catch {
            throw Language.Model.Error(error.reason, tokens: error.tokens ?? reply.tokens)
        }
        return reply
    }
}

extension Language.Model.Pieces {
    func metered(
        by meter: Language.Model.Meter,
        bound: @escaping @Sendable () -> Language.Model.Tokens
    ) -> Self {
        Self(start: {
            var pieces = self.makeAsyncIterator()
            var open: Language.Model.Reservation?
            var reserved = false
            return { () async throws(Language.Model.Error) -> Language.Model.Reply? in
                if !reserved {
                    do throws(Language.Model.Meter.Error) {
                        open = try await meter.reserve(bound())
                    } catch {
                        throw Language.Model.Error(.refused(error))
                    }
                    reserved = true
                }
                do throws(Language.Model.Error) {
                    let piece = try await pieces.next()
                    if let reservation = open, piece == nil || piece?.tokens != nil {
                        open = nil
                        await meter.settle(reservation, used: piece?.tokens ?? reservation.tokens)
                    }
                    return piece
                } catch {
                    if let reservation = open {
                        open = nil
                        await meter.settle(reservation, used: error.tokens ?? reservation.tokens)
                    }
                    throw error
                }
            }
        })
    }
}
