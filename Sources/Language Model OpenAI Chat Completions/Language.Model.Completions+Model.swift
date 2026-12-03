#if OpenAIChatCompletions
    public import Byte
    public import HTTP
    public import HTTP_Client
    public import Language_Model
    public import OpenAI_Chat_Completions
    public import RFC_9110
    internal import RFC_3986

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
#endif
