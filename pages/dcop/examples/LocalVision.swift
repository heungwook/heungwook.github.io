import Foundation
import LiteRTLM

// Create once per model. Supply a writable cache specific to that bundle.
func loadVision(path: String, cache: String, context: Int) async throws -> Engine {
    let config = try EngineConfig(modelPath: path, backend: .gpu,
                                  visionBackend: .gpu, maxNumTokens: context,
                                  cacheDir: cache)
    let engine = Engine(engineConfig: config)
    try await engine.initialize()
    return engine
}

// Use a fresh conversation for each independent image.
func describe(_ jpeg: Data, prompt: String, engine: Engine,
              limit: Int) async throws -> String {
    let sampler = try SamplerConfig(topK: 1, topP: 1.0, temperature: 1.0)
    let mode = ThinkingConfig(enableThinking: false)
    let options = ConversationConfig(samplerConfig: sampler, thinkingConfig: mode)
    let session = try await engine.createConversation(with: options)
    let input = Message(contents: [.imageData(jpeg), .text(prompt)])
    let reply = try await session.sendMessage(input, maxOutputTokens: limit,
                                               thinkingConfig: mode)
    return reply.contents.contents.compactMap { part -> String? in
        if case let .text(value) = part { return value }
        return nil
    }.joined()
}
