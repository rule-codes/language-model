#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Transcript.ToolCall {
            init(_ use: Language.Model.Use) throws(Language.Model.Error) {
                let arguments: GeneratedContent
                do {
                    arguments = try GeneratedContent(json: use.arguments)
                } catch {
                    throw Language.Model.Error(.rejected("The arguments of the use \(use.id) are not JSON."))
                }
                self.init(id: use.id, toolName: use.name, arguments: arguments)
            }
        }
    #endif
#endif
