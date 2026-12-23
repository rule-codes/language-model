#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Pieces {
            struct Reader {
                let session: Language.Model.Turn.Session
                var snapshots: LanguageModelSession.ResponseStream<String>.AsyncIterator
                var growth = Language.Model.Growth()
                var ended = false

                init(_ session: Language.Model.Turn.Session) {
                    self.session = session
                    self.snapshots = session.session.streamResponse(to: session.prompt).makeAsyncIterator()
                }
            }
        }

        extension Language.Model.Pieces.Reader {
            mutating func next() async throws(Language.Model.Error) -> Language.Model.Reply? {
                guard !ended else { return nil }
                do throws(any Swift.Error) {
                    while let snapshot = try await snapshots.next() {
                        if let text = growth.piece(from: snapshot.content) { return Language.Model.Reply(text: text) }
                    }
                } catch {
                    ended = true
                    var reply = try session.halted(error)
                    guard let rest = growth.rest(of: reply.text) else {
                        throw Language.Model.Error(.malformed, tokens: reply.tokens)
                    }
                    reply.text = rest
                    return reply
                }
                ended = true
                guard growth.isWhole else { throw Language.Model.Error(.malformed, tokens: session.tokens) }
                return session.tokens.map { Language.Model.Reply(text: "", tokens: $0) }
            }
        }
    #endif
#endif
