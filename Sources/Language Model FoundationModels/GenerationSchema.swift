#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import JSON_Schema
        import Language_Model

        extension GenerationSchema {
            init(_ shape: JSON_Schema) throws(Language.Model.Error) {
                let root = try DynamicGenerationSchema(shape, name: "reply")
                var dependencies: [DynamicGenerationSchema] = []
                if case .object(let object) = shape {
                    for case .defs(let members) in object.keywords {
                        for member in members {
                            dependencies.append(try DynamicGenerationSchema(member.schema, name: "#/$defs/\(member.name)"))
                        }
                    }
                }
                do {
                    self = try GenerationSchema(root: root, dependencies: dependencies)
                } catch {
                    throw Language.Model.Error(.rejected("\(error)"))
                }
            }
        }
    #endif
#endif
