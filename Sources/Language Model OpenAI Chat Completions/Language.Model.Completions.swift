#if OpenAIChatCompletions
    public import Language_Model
    public import OpenAI_Chat_Completions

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
#endif
