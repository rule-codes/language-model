public import Interface
public import Language

extension Language.Model {
    @Interface
    public struct Meter: Language.Model.Meter.Interface, Sendable {
        public protocol Interface {
            func reserve(
                _ tokens: Language.Model.Tokens
            ) async throws(Language.Model.Meter.Error) -> Language.Model.Reservation

            func settle(
                _ reservation: Language.Model.Reservation,
                used: Language.Model.Tokens
            )
                async
        }
    }
}

extension Language.Model.Meter.Reserve.Input: Sendable {}
extension Language.Model.Meter.Settle.Input: Sendable {}
