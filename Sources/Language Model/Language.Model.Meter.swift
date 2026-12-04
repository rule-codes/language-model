public import Language
public import Interface

extension Language.Model {
    /// The contract of a token meter: reserve an upper bound before a call, settle with what was used after.
    ///
    /// The meter's storage is the user's. A meter refuses a reservation when the allowance of the
    /// reservation's day or month is spent; `settle` replaces the reserved count with the count used.
    @Interface
    public struct Meter: Language.Model.Meter.Interface, Sendable {
        public protocol Interface {
            /// Reserves `tokens` on the meter's current day and month, or refuses when that would pass the allowance.
            func reserve(
                _ tokens: Language.Model.Tokens
            ) async throws(Language.Model.Meter.Error) -> Language.Model.Reservation

            /// Settles `reservation` with the tokens the call used, which may be more or fewer than it reserved.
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
