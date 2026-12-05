#if OpenAIChatCompletions
    public import Byte
    public import HTTP
    public import HTTP_Client
    public import Language_Model
    public import OpenAI_Chat_Completions
    internal import IETF_RFC_3986
    internal import IETF_RFC_8259
    public import IETF_RFC_9110
    internal import WHATWG_HTML_Server_Sent_Events
    internal import WHATWG_HTML

    extension Language.Model {
        /// A model served in the Chat Completions wire format (`OpenAI.Chat.Completions`): where it is, which
        /// model it is, the key, and the most tokens an answer may take.
        ///
        /// ```swift
        /// let completions = Language.Model.Completions(model: "gpt-5", key: key, limit: 4096)
        /// let model = completions.model(over: client).metered(by: meter, bound: completions.bound)
        /// ```
        public struct Completions: Sendable, Hashable {
            public var address: OpenAI.Chat.Completions.Address
            /// The model's id, as the provider names it.
            public var model: String
            /// The API key, sent as a bearer token.
            public var key: String
            /// The most tokens an answer may take: the request's `max_completion_tokens`.
            public var limit: Language.Model.Tokens

            public init(
                address: OpenAI.Chat.Completions.Address = .openAI,
                model: String,
                key: String,
                limit: Language.Model.Tokens
            ) {
                self.address = address
                self.model = model
                self.key = key
                self.limit = limit
            }
        }
    }

    extension Language.Model.Completions {
        /// The request body for `turn`.
        ///
        /// The instructions are a `system` message first, left out when empty. What the person said is a
        /// `user` message, what the model said an `assistant` message with its tool calls, and a result a
        /// `tool` message under its use's id. Each tool is a function whose parameters are a JSON Schema
        /// object of strings, with the required ones listed; a turn with no tools sends no `tools`.
        public func request(_ turn: Language.Model.Turn) -> OpenAI.Chat.Completions.Request {
            request(turn, stream: false)
        }

        /// The request body for `turn`, streamed: the body of `request(_:)` with `stream: true`, which also
        /// asks for the usage.
        public func request(streaming turn: Language.Model.Turn) -> OpenAI.Chat.Completions.Request {
            request(turn, stream: true)
        }

        func request(_ turn: Language.Model.Turn, stream: Bool) -> OpenAI.Chat.Completions.Request {
            var messages: [OpenAI.Chat.Completions.Message] = []
            if !turn.instructions.isEmpty { messages.append(.system(.text(turn.instructions))) }
            for entry in turn.entries {
                switch entry {
                case .person(let text):
                    messages.append(.user(.text(text)))

                case .model(let text, let uses):
                    messages.append(
                        .assistant(
                            .init(
                                content: text.isEmpty ? nil : text,
                                toolCalls: uses.isEmpty
                                    ? nil
                                    : uses.map { .init(id: $0.id, name: $0.name, arguments: $0.arguments) }
                            )
                        )
                    )

                case .result(let result):
                    messages.append(.tool(.init(id: result.id, content: .text(result.text))))
                }
            }
            return OpenAI.Chat.Completions.Request(
                model: model,
                messages: messages,
                tools: turn.tools.isEmpty ? nil : turn.tools.map(Self.tool),
                stream: stream ? true : nil,
                maxCompletionTokens: limit.count,
                streamOptions: stream ? .init(includeUsage: true) : nil
            )
        }

        /// The upper bound of a call for `turn`, for a meter: the request's size in bytes plus the answer's limit.
        public func bound(_ turn: Language.Model.Turn) -> Language.Model.Tokens {
            Language.Model.Tokens(.init(UInt(request(turn).bytes.count))) + limit
        }

        static func tool(_ tool: Language.Model.Tool) -> OpenAI.Chat.Completions.Tool {
            let properties = tool.parameters.map {
                parameter -> (key: String, value: IETF.RFC.`8259`.Value) in
                (parameter.name, ["type": "string", "description": .string(parameter.description)])
            }
            let required = tool.parameters.filter(\.required).map {
                IETF.RFC.`8259`.Value.string($0.name)
            }
            let schema: IETF.RFC.`8259`.Value = .object(
                .init([
                    ("type", "object"),
                    ("properties", .object(.init(properties))),
                    ("required", .array(.init(required))),
                ])
            )
            return .init(name: tool.name, description: tool.description, parameters: schema)
        }
    }

    extension Language.Model.Completions {
        /// The model over `client`: each call sends the request for its turn and reads the reply.
        ///
        /// A client that cannot reach the address fails the call with `.unreachable`, or `.malformed` when the
        /// client finds the request malformed.
        public func model(over client: HTTP.Client) -> Language.Model {
            Language.Model { input throws(Language.Model.Error) in
                let response: IETF.RFC.`9110`.Message.Response<[Byte]>
                do throws(HTTP.Client.Error) {
                    response = try await client.send(message(request(input.turn)))
                } catch {
                    throw Self.failure(error)
                }
                return try reply(response)
            }
        }

        /// The HTTP request that carries `body`: `POST` to the address over HTTPS, with the key and JSON.
        public func message(
            _ body: OpenAI.Chat.Completions.Request
        ) -> IETF.RFC.`9110`.Message.Request<[Byte]> {
            var headers: IETF.RFC.`9110`.Message.Headers = [
                .init(
                    name: .init(unchecked: OpenAI.Chat.Completions.Authorization.header),
                    value: .init(unchecked: OpenAI.Chat.Completions.Authorization.bearer(key))
                ),
                .init(name: .contentType, value: .init(unchecked: "application/json")),
            ]
            if body.stream == true {
                headers.append(.init(name: .accept, value: .init(unchecked: "text/event-stream")))
            }
            return .init(
                method: .init(rawValue: OpenAI.Chat.Completions.method),
                target: .init(unchecked: "https://" + Self.host(address.host) + address.path),
                headers: headers,
                content: [Byte](bitPatterns: body.bytes)
            )
        }

        static func host(_ host: IETF.RFC.`3986`.URI.Host) -> String {
            switch host {
            case .registeredName(let name): name
            case .ipv4(let address): "\(address)"
            case .ipv6(let address): "[\(address)]"
            }
        }

        static func failure(_ error: HTTP.Client.Error) -> Language.Model.Error {
            switch error {
            case .malformed: Language.Model.Error(.malformed)
            case .unreachable, .interrupted: Language.Model.Error(.unreachable)
            }
        }
    }

    extension Language.Model.Completions {
        /// The reply in `response`, an answer to a request that does not stream.
        ///
        /// - Throws: `.rejected` with the error body's message, or with the status when the body has none,
        ///   for a status other than 200; `.malformed` when the body is not a completion with a choice.
        public func reply(
            _ response: IETF.RFC.`9110`.Message.Response<[Byte]>
        ) throws(Language.Model.Error) -> Language.Model.Reply {
            let body = Array((response.content ?? []).lazy.map(\.bitPattern))
            guard response.status == .ok else { throw Self.rejection(response.status, body: body) }
            let completion: OpenAI.Chat.Completions.Completion
            do throws(OpenAI.Chat.Completions.Decode.Error) {
                completion = try .init(bytes: body)
            } catch {
                throw Language.Model.Error(.malformed)
            }
            let tokens = completion.usage.map { Language.Model.Tokens($0.totalTokens) }
            guard let message = completion.choices.first?.message else {
                throw Language.Model.Error(.malformed, tokens: tokens)
            }
            return Language.Model.Reply(
                text: message.content ?? "",
                uses: (message.toolCalls ?? []).map(Self.use),
                tokens: tokens
            )
        }

        static func use(_ call: OpenAI.Chat.Completions.Tool.Call) -> Language.Model.Use {
            .init(id: call.id, name: call.name, arguments: call.arguments)
        }

        static func rejection(_ status: IETF.RFC.`9110`.Status, body: [UInt8]) -> Language.Model.Error {
            do throws(OpenAI.Chat.Completions.Decode.Error) {
                let error = try OpenAI.Chat.Completions.Error(bytes: body)
                return Language.Model.Error(.rejected("\(status.code) \(error.type): \(error.message)"))
            } catch {
                return Language.Model.Error(.rejected("\(status.code)"))
            }
        }
    }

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
                    response = try await client.send(message(request(streaming: input.turn)))
                } catch {
                    throw Self.failure(error)
                }
                guard response.status == .ok else {
                    var body: [UInt8] = []
                    if let content = response.content {
                        do throws(HTTP.Client.Error) {
                            for try await chunk in content { body.append(contentsOf: chunk.lazy.map(\.bitPattern)) }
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
                        for event in parser.parse(chunk.lazy.map(\.bitPattern)) {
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
