#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import Cardinal
        import FoundationModels
        import IETF_RFC_8259
        import JSON_Schema
        import Language_Model

        extension Language.Model {
            struct Guide {
                var reference: String?

                var values: [IETF.RFC.`8259`.Value]?

                var choices: [JSON_Schema] = []

                var kinds: [JSON_Schema::JSON_Schema.Kind] = []

                var members: [JSON_Schema::JSON_Schema.Member] = []

                var required: Set<String> = []

                var items: JSON_Schema?

                var fewest: Int?

                var most: Int?

                var integers: [GenerationGuide<Int>] = []

                var numbers: [GenerationGuide<Double>] = []

                var description: String?
            }
        }

        extension Language.Model.Guide {
            init(_ object: JSON_Schema::JSON_Schema.Object) {
                self.init()
                for keyword in object.keywords { read(keyword) }
                guard kinds.isEmpty else { return }
                if !members.isEmpty {
                    kinds = [.object]
                } else if items != nil {
                    kinds = [.array]
                }
            }

            static func description(of schema: JSON_Schema) -> String? {
                guard case .object(let object) = schema else { return nil }
                for case .description(let text) in object.keywords { return text }
                return nil
            }

            static func name(_ pointer: String) -> String {
                let definitions = "#/$defs/"
                let path = pointer.hasPrefix(definitions) ? "defs." + pointer.dropFirst(definitions.count) : pointer
                var name = ""
                for byte in path.utf8 {
                    switch byte {
                    case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
                        UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "."), UInt8(ascii: "_"), UInt8(ascii: "-"):
                        name.unicodeScalars.append(Unicode.Scalar(byte))

                    default:
                        name += "-" + String(byte, radix: 16)
                    }
                }
                return name
            }

            private mutating func read(_ keyword: JSON_Schema::JSON_Schema.Keyword) {
                switch keyword {
                case .ref(let uri): reference = uri.value
                case .enum(let values): self.values = values
                case .const(let value): values = [value]
                case .anyOf(let schemas), .oneOf(let schemas): choices = schemas
                case .type(.one(let kind)): kinds = [kind]
                case .type(.any(let kinds)): self.kinds = kinds
                case .properties(let members): self.members = members
                case .required(let names): required = Set(names)
                case .items(let schema): items = schema
                case .minItems(let count): fewest = Int(clamping: count)
                case .maxItems(let count): most = Int(clamping: count)
                case .description(let text): description = text
                default: bound(keyword)
                }
            }

            private mutating func bound(_ keyword: JSON_Schema::JSON_Schema.Keyword) {
                switch keyword {
                case .minimum(let number):
                    if let least = Int(exactly: number.double.rounded(.up)) { integers.append(.minimum(least)) }
                    numbers.append(.minimum(number.double))

                case .exclusiveMinimum(let number):
                    if let below = Int(exactly: number.double.rounded(.down)) { integers.append(.minimum(below + 1)) }
                    numbers.append(.minimum(number.double.nextUp))

                case .maximum(let number):
                    if let greatest = Int(exactly: number.double.rounded(.down)) { integers.append(.maximum(greatest)) }
                    numbers.append(.maximum(number.double))

                case .exclusiveMaximum(let number):
                    if let above = Int(exactly: number.double.rounded(.up)), above > .min {
                        integers.append(.maximum(above - 1))
                    }
                    numbers.append(.maximum(number.double.nextDown))

                default:
                    return
                }
            }
        }
    #endif
#endif
