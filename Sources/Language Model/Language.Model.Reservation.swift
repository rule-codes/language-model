public import Calendar_Gregorian
public import Language
public import Time

extension Language.Model {
    public struct Reservation: Sendable, Hashable {
        public var tokens: Language.Model.Tokens

        public var day: Calendar.Gregorian.Date

        public init(tokens: Language.Model.Tokens, day: Calendar.Gregorian.Date) {
            self.tokens = tokens
            self.day = day
        }
    }
}

extension Language.Model.Reservation {
    public var month: Calendar.Gregorian.Date { day.firstOfMonth }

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
