#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import Cardinal
        import FoundationModels
        import IETF_RFC_8259
        import JSON_Schema
        import Language_Model

        extension DynamicGenerationSchema {
            init(_ shape: JSON_Schema, name: String) throws(Language.Model.Error) {
                guard case .object(let object) = shape else { throw Self.unstated(name) }
                let guide = Language.Model.Guide(object)
                let name = Language.Model.Guide.name(name)
                if let reference = guide.reference {
                    self.init(referenceTo: Language.Model.Guide.name(reference))
                } else if let values = guide.values {
                    try self.init(values, name: name, description: guide.description)
                } else if !guide.choices.isEmpty {
                    try self.init(guide.choices, name: name, description: guide.description)
                } else if guide.kinds.count == 1 {
                    try self.init(guide.kinds[0], of: guide, name: name)
                } else {
                    guard !guide.kinds.isEmpty else { throw Self.unstated(name) }
                    let choices = try guide.kinds.map { kind throws(Language.Model.Error) in
                        try DynamicGenerationSchema(kind, of: guide, name: "\(name).\(kind.name)")
                    }
                    self.init(name: name, description: guide.description, anyOf: choices)
                }
            }

            init(_ choices: [JSON_Schema], name: String, description: String?) throws(Language.Model.Error) {
                var schemas: [DynamicGenerationSchema] = []
                for (index, choice) in choices.enumerated() {
                    schemas.append(try DynamicGenerationSchema(choice, name: "\(name).\(index)"))
                }
                self.init(name: name, description: description, anyOf: schemas)
            }

            init(_ values: [IETF.RFC.`8259`.Value], name: String, description: String?) throws(Language.Model.Error) {
                let texts = values.compactMap(\.string)
                let nullable = values.contains(.null)
                guard !texts.isEmpty, texts.count + (nullable ? 1 : 0) == values.count else { throw Self.unstated(name) }
                if nullable {
                    self.init(
                        name: name,
                        description: description,
                        anyOf: [DynamicGenerationSchema(name: "\(name).string", anyOf: texts), .null]
                    )
                } else {
                    self.init(name: name, description: description, anyOf: texts)
                }
            }

            init(_ kind: JSON_Schema::JSON_Schema.Kind, of guide: Language.Model.Guide, name: String) throws(Language.Model.Error) {
                switch kind {
                case .null:
                    self = .null

                case .boolean:
                    self.init(type: Bool.self)

                case .string:
                    self.init(type: String.self)

                case .integer:
                    self.init(type: Int.self, guides: guide.integers)

                case .number:
                    self.init(type: Double.self, guides: guide.numbers)

                case .array:
                    guard let items = guide.items else { throw Self.unstated("\(name).items") }
                    self.init(
                        arrayOf: try DynamicGenerationSchema(items, name: "\(name).items"),
                        minimumElements: guide.fewest,
                        maximumElements: guide.most
                    )

                case .object:
                    let properties = try guide.members.map { member throws(Language.Model.Error) in
                        DynamicGenerationSchema.Property(
                            name: member.name,
                            description: Language.Model.Guide.description(of: member.schema),
                            schema: try DynamicGenerationSchema(member.schema, name: "\(name).\(member.name)"),
                            isOptional: !guide.required.contains(member.name)
                        )
                    }
                    self.init(name: name, description: guide.description, properties: properties)
                }
            }

            static func unstated(_ name: String) -> Language.Model.Error {
                Language.Model.Error(.rejected("The model on the device cannot be held to the shape of \(name)."))
            }
        }
    #endif
#endif
