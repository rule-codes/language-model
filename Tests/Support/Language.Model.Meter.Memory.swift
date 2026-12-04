public import Calendar_Gregorian
public import Language_Model
public import Time

extension Language.Model.Meter {
    /// A meter that keeps its counts in memory, for tests: the reserved and used tokens of each day and month.
    ///
    /// The day of a reservation is the calendar day that holds `now()` under `rule`. A reservation is refused
    /// when the day's or the month's count, with the new tokens, would pass the allowance. Settling replaces
    /// the reserved tokens with the used ones, on the reservation's own day and month.
    public actor Memory {
        public let allowance: Language.Model.Meter.Allowance
        let rule: Time.Zone.Rule
        let now: @Sendable () -> Time.Instant

        /// What the meter was asked, in order.
        public private(set) var events: [Language.Model.Meter.Memory.Event] = []

        var days: [Calendar.Gregorian.Date: Language.Model.Tokens] = [:]
        var months: [Calendar.Gregorian.Date: Language.Model.Tokens] = [:]

        public init(
            allowance: Language.Model.Meter.Allowance,
            rule: Time.Zone.Rule = .init { _ in .utc },
            now: @escaping @Sendable () -> Time.Instant
        ) {
            self.allowance = allowance
            self.rule = rule
            self.now = now
        }
    }
}

extension Language.Model.Meter.Memory {
    public enum Event: Sendable, Hashable {
        case reserved(Language.Model.Meter.Reservation)
        case refused(Language.Model.Tokens, Language.Model.Meter.Refusal)
        case settled(Language.Model.Meter.Reservation, used: Language.Model.Tokens)
    }
}

extension Language.Model.Meter.Memory {
    /// The meter contract over this memory.
    public nonisolated var meter: Language.Model.Meter {
        Language.Model.Meter(
            reserve: { input throws(Language.Model.Meter.Refusal) in try await self.reserve(input.tokens)
            },
            settle: { input in await self.settle(input.reservation, used: input.used) }
        )
    }

    /// The tokens counted on `day`: reserved and not settled, and used.
    public func count(day: Calendar.Gregorian.Date) -> Language.Model.Tokens { days[day] ?? .zero }

    /// The tokens counted in the month of `day`.
    public func count(month day: Calendar.Gregorian.Date) -> Language.Model.Tokens {
        months[day.firstOfMonth] ?? .zero
    }

    func reserve(
        _ tokens: Language.Model.Tokens
    ) throws(Language.Model.Meter.Refusal) -> Language.Model.Meter.Reservation {
        let reservation: Language.Model.Meter.Reservation
        do throws(Language.Model.Meter.Refusal) {
            reservation = try .init(tokens: tokens, at: now(), in: rule)
        } catch {
            events.append(.refused(tokens, error))
            throw error
        }
        if count(day: reservation.day) + tokens > allowance.day {
            events.append(.refused(tokens, .day))
            throw .day
        }
        if count(month: reservation.day) + tokens > allowance.month {
            events.append(.refused(tokens, .month))
            throw .month
        }
        days[reservation.day] = count(day: reservation.day) + tokens
        months[reservation.month] = count(month: reservation.day) + tokens
        events.append(.reserved(reservation))
        return reservation
    }

    func settle(_ reservation: Language.Model.Meter.Reservation, used: Language.Model.Tokens) {
        days[reservation.day] = count(day: reservation.day).less(reservation.tokens) + used
        months[reservation.month] = count(month: reservation.day).less(reservation.tokens) + used
        events.append(.settled(reservation, used: used))
    }
}
