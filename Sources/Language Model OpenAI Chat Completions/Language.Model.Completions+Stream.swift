#if OpenAIChatCompletions
    import Byte
    public import HTTP
    public import HTTP_Client
    public import Language_Model
    import OpenAI_Chat_Completions
    import RFC_9110
    import WHATWG_HTML_Server_Sent_Events
    import WHATWG_HTML_Shared

    extension Language.Model.Completions {
        /// The model over a streaming `client`: each call sends its request with `stream: true`, gives each
        /// piece of the text to `text` as it arrives, and replies with the whole answer when the stream ends.
        ///
        /// The events are read with `WHATWG.HTML.Event.Stream.Parser`; the first choice's text pieces are
        /// joined, its tool-call deltas are joined with `Tool.Call.join`, and the usage is the usage chunk's.
        /// The stream ends at `[DONE]` or at the end of the body. For the same events the reply equals the
        /// reply to the same answer not streamed.
        ///
        /// - Throws: as `model(over:)` for the status and the transport; `.malformed` when an event is not a
        ///   chunk or the tool-call deltas do not join; `.unreachable` when the body breaks; `.cancelled` when
        ///   the task is cancelled while the body is read.
        public func model(
            over client: HTTP.Client.Streaming,
            text: @escaping @Sendable (String) async -> Void
        ) -> Language.Model {
            Language.Model { input throws(Language.Model.Error) in
                let response: IETF.RFC.`9110`.Message.Response<HTTP.Client.Body>
                do throws(HTTP.Client.Error) {
                    response = try await client.send(message(request(input.turn, stream: true)))
                } catch {
                    throw Self.failure(error)
                }
                guard response.status == .ok else {
                    var body: [UInt8] = []
                    if let content = response.content {
                        do throws(HTTP.Client.Error) {
                            for try await chunk in content { body.append(contentsOf: chunk.bitPatterns) }
                        } catch {}
                    }
                    throw Self.rejection(response.status, body: body)
                }
                return try await Self.read(response.content, text: text)
            }
        }

        static func read(
            _ body: HTTP.Client.Body?,
            text: @Sendable (String) async -> Void
        ) async throws(Language.Model.Error) -> Language.Model.Reply {
            var parser = WHATWG.HTML.Event.Stream.Parser()
            var answer = ""
            var deltas: [OpenAI.Chat.Completions.Tool.Call.Delta] = []
            var tokens: Language.Model.Tokens?
            var malformed = false
            if let body {
                do throws(HTTP.Client.Error) {
                    reading: for try await chunk in body {
                        for event in parser.parse(chunk.bitPatterns) {
                            guard let data = event.data else { continue }
                            let decoded: OpenAI.Chat.Completions.Stream.Event
                            do throws(OpenAI.Chat.Completions.Decode.Error) {
                                decoded = try .init(data: data)
                            } catch {
                                malformed = true
                                break reading
                            }
                            guard case .chunk(let piece) = decoded else { break reading }
                            if let usage = piece.usage { tokens = Language.Model.Tokens(usage.totalTokens) }
                            guard let choice = piece.choices.first(where: { $0.index == .zero }) else { continue }
                            if let content = choice.delta.content, !content.isEmpty {
                                answer += content
                                await text(content)
                            }
                            deltas += choice.delta.toolCalls ?? []
                        }
                    }
                } catch {
                    throw Language.Model.Error(Task.isCancelled ? .cancelled : .unreachable, tokens: tokens)
                }
            }
            guard !malformed else { throw Language.Model.Error(.malformed, tokens: tokens) }
            let calls: [OpenAI.Chat.Completions.Tool.Call]
            do throws(OpenAI.Chat.Completions.Decode.Error) {
                calls = try OpenAI.Chat.Completions.Tool.Call.join(deltas)
            } catch {
                throw Language.Model.Error(.malformed, tokens: tokens)
            }
            return Language.Model.Reply(text: answer, uses: calls.map(Self.use), tokens: tokens)
        }
    }
#endif
