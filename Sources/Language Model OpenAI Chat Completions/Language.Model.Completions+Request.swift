#if OpenAIChatCompletions
    public import Language_Model
    public import OpenAI_Chat_Completions
    import RFC_8259

    extension Language.Model.Completions {
        /// The request body for `turn`.
        ///
        /// The instructions are a `system` message first, left out when empty. What the person said is a
        /// `user` message, what the model said an `assistant` message with its tool calls, and a result a
        /// `tool` message under its use's id. Each tool is a function whose parameters are a JSON Schema
        /// object of strings, with the required ones listed; a turn with no tools sends no `tools`. A
        /// streamed request also asks for the usage.
        public func request(
            _ turn: Language.Model.Turn,
            stream: Bool = false
        )
            -> OpenAI.Chat.Completions.Request
        {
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
#endif
