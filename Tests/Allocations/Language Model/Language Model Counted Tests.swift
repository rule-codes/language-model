#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Calendar_Gregorian
    import Cardinal
    import Language_Model
    import Testing
    import Time

    extension Allocations {
        static let turn = Language.Model.Turn(entries: [.person("Hello.")])

        static let echo = Language.Model { _ throws(Language.Model.Error) in
            Language.Model.Reply(text: "Hi.", tokens: 42)
        }

        static func meter(on day: Calendar.Gregorian.Date) -> Language.Model.Meter {
            Language.Model.Meter(
                reserve: { input throws(Language.Model.Meter.Error) in
                    Language.Model.Reservation(tokens: input.tokens, day: day)
                },
                settle: { _ in }
            )
        }

        @Test(.timeLimit(.minutes(1)))
        func `Tokens, reservation, metering and an answer`() async throws {
            let day = try Calendar.Gregorian.Date(year: 2026, month: .december, day: 12)
            let meter = Self.meter(on: day)
            let reservation = Language.Model.Reservation(tokens: 100, day: day)
            let instant = Time.Instant(secondsSinceUnixEpoch: 1_796_119_200)
            let rule = Time.Zone.Rule { _ in .utc }
            Self.record("Language.Model.Tokens.init(_:)", expected: 0) {
                Benchmark.consume(Language.Model.Tokens(Cardinal(42)))
            }
            Self.record("Language.Model.Reservation.init(tokens:day:)", expected: 0) {
                Benchmark.consume(Language.Model.Reservation(tokens: 100, day: day))
            }
            Self.record("Language.Model.Reservation.init(tokens:at:in:)", expected: 154) {
                do throws(Language.Model.Meter.Error) {
                    Benchmark.consume(try Language.Model.Reservation(tokens: 100, at: instant, in: rule))
                } catch {}
            }
            Self.record("Language.Model.Reservation.month", expected: 0) { Benchmark.consume(reservation.month) }
            Self.record("Language.Model.metered(by:bound:)", expected: 2) {
                Benchmark.consume(Self.echo.metered(by: meter) { _ in 100 })
            }
            Self.record("Language.Model.answer(_:rounds:uses:observe:perform:)", expected: 1) {
                do throws(Language.Model.Error) {
                    Benchmark.consume(try await Self.echo.answer(Self.turn, rounds: .one, uses: .one) { _ in "" })
                } catch {}
            }
        }
    }
#endif
