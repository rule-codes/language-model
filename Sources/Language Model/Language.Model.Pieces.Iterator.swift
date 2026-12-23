public import Language

extension Language.Model.Pieces {
    public struct Iterator {
        var pull: Next?

        init(_ next: @escaping Next) {
            self.pull = next
        }
    }
}

extension Language.Model.Pieces.Iterator: AsyncIteratorProtocol {
    public typealias Element = Language.Model.Reply

    public typealias Failure = Language.Model.Error

    public mutating func next() async throws(Language.Model.Error) -> Language.Model.Reply? {
        guard let pull else { return nil }
        do throws(Language.Model.Error) {
            if let piece = try await pull() { return piece }
        } catch {
            self.pull = nil
            throw error
        }
        self.pull = nil
        return nil
    }
}
