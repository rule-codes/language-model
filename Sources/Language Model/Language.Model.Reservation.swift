public import Language
public import Calendar_Gregorian
public import Time

extension Language.Model {
    /// Tokens held on one calendar day, until they are settled.
    public struct Reservation: Sendable, Hashable {
        /// The upper bound held.
        public var tokens: Language.Model.Tokens

        /// The day the tokens are held on; the month is the month of this day.
        public var day: Calendar.Gregorian.Date

        public init(tokens: Language.Model.Tokens, day: Calendar.Gregorian.Date) {
            self.tokens = tokens
            self.day = day
        }
    }
}

extension Language.Model.Reservation {
    /// The first day of the reservation's month, which names the month.
    public var month: Calendar.Gregorian.Date { day.firstOfMonth }

    /// A reservation of `tokens` on the calendar day that holds `instant` under `rule`.
    ///
    /// - Throws: `Meter.Error.calendar` when the instant's local date-time leaves the range of `Time.Instant`.
    public init(
        tokens: Language.Model.Tokens,
        at instant: Time.Instant,
        in rule: Time.Zone.Rule
    ) throws(Language.Model.Meter.Error) {
        do throws(Calendar.Gregorian.Conversion.Error) {
            self.init(tokens: tokens, day: try Calendar.Gregorian.Date.today(in: rule, at: instant))
        } catch {
            throw .calendar
        }
    }
}
