#if FoundationModels
    #if canImport(FoundationModels) && !os(tvOS) && !os(watchOS)
        import FoundationModels
        import Language_Model

        extension Language.Model {
            struct Rehearsal: FoundationModels.LanguageModel {
                enum Answer: Hashable, Sendable {
                    case text(String)

                    case calls([Language.Model.Use])

                    case refusal(String)

                    case timeout
                }

                var answer: Answer

                var capabilities: LanguageModelCapabilities { LanguageModelCapabilities([.guidedGeneration, .toolCalling]) }

                var executorConfiguration: Answer { answer }
            }
        }

        extension Language.Model.Rehearsal {
            struct Executor: LanguageModelExecutor {
                typealias Model = Language.Model.Rehearsal

                let answer: Answer

                init(configuration: Answer) {
                    answer = configuration
                }

                func respond(
                    to request: LanguageModelExecutorGenerationRequest,
                    model: Language.Model.Rehearsal,
                    streamingInto channel: LanguageModelExecutorGenerationChannel
                ) async throws {
                    switch answer {
                    case .text(let text):
                        await channel.send(.response(action: .appendText(text, tokenCount: 3)))
                        await channel.send(
                            .response(
                                action: .updateUsage(
                                    input: .init(totalTokenCount: 10, cachedTokenCount: 0),
                                    output: .init(totalTokenCount: 3, reasoningTokenCount: 0)
                                )
                            )
                        )

                    case .calls(let uses):
                        for use in uses {
                            await channel.send(
                                .toolCalls(
                                    action: .toolCall(
                                        id: use.id,
                                        name: use.name,
                                        action: .appendArguments(use.arguments, tokenCount: 4)
                                    )
                                )
                            )
                        }

                    case .refusal(let text):
                        throw LanguageModelError.guardrailViolation(.init(debugDescription: text))

                    case .timeout:
                        throw LanguageModelError.timeout(.init(debugDescription: "too slow"))
                    }
                }
            }
        }
    #endif
#endif
