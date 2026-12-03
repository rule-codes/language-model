#if OpenAIChatCompletions
    public import Byte
    public import Language_Model
    import OpenAI_Chat_Completions
    public import RFC_9110

    extension Language.Model.Completions {
        /// The reply in `response`, an answer to a request that does not stream.
        ///
        /// - Throws: `.rejected` with the error body's message, or with the status when the body has none,
        ///   for a status other than 200; `.malformed` when the body is not a completion with a choice.
        public func reply(
            _ response: IETF.RFC.`9110`.Message.Response<[Byte]>
        ) throws(Language.Model.Error) -> Language.Model.Reply {
            let body = Array((response.content ?? []).bitPatterns)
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

        static func use(_ call: OpenAI.Chat.Completions.Tool.Call) -> Language.Model.Tool.Use {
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
#endif
