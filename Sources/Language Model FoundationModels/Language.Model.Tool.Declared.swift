#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model.Tool {
            struct Declared: FoundationModels.Tool {
                let name: String

                let description: String

                let parameters: GenerationSchema

                init(_ tool: Language.Model.Tool) throws(Language.Model.Error) {
                    name = tool.name
                    description = tool.description
                    let root = DynamicGenerationSchema(
                        name: tool.name,
                        properties: tool.parameters.map { parameter in
                            DynamicGenerationSchema.Property(
                                name: parameter.name,
                                description: parameter.description,
                                schema: DynamicGenerationSchema(type: String.self),
                                isOptional: !parameter.required
                            )
                        }
                    )
                    do {
                        parameters = try GenerationSchema(root: root, dependencies: [])
                    } catch {
                        throw Language.Model.Error(.rejected("\(error)"))
                    }
                }
            }
        }

        extension Language.Model.Tool.Declared {
            func call(arguments: GeneratedContent) async throws(Halt) -> String {
                throw Halt()
            }
        }
    #endif
#endif
