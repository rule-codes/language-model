public import Language

extension Language.Model.Meter {
    /// Why a meter refused a reservation.
    public enum Error: Swift.Error, Sendable, Hashable {
        /// The day's allowance would be passed.
        case day

        /// The month's allowance would be passed.
        case month

        /// The instant has no calendar day the meter can count on.
        case calendar
    }
}
