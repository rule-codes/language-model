import Calendar_Gregorian
import Language_Model
import Language_Model_Test_Support
import Standard_Library_Extensions_Test_Support
import Synchronization
import Testing
import Time

extension Language.Model {
    @Suite struct `metered Tests` {
        final class Now: Sendable {
            let seconds: Atomic<Int64>
            init(_ seconds: Int64) { self.seconds = .init(seconds) }
            func set(_ value: Int64) { seconds.store(value, ordering: .relaxed) }
            func callAsFunction() -> Time.Instant {
                .init(secondsSinceUnixEpoch: seconds.load(ordering: .relaxed))
            }
        }

        static let morning: Int64 = 1_796_119_200
        static let night: Int64 = 1_796_167_800
        static let tomorrow: Int64 = 1_796_198_400
        static let january: Int64 = 1_798_794_000

        static var first: Calendar.Gregorian.Date {
            get throws { try .init(year: 2026, month: .december, day: 1) }
        }
        static var second: Calendar.Gregorian.Date {
            get throws { try .init(year: 2026, month: .december, day: 2) }
        }

        static let turn = Language.Model.Turn(entries: [.person("Hello.")])

        static func memory(
            day: Language.Model.Tokens = 1000,
            month: Language.Model.Tokens = 10_000,
            at now: Now = Now(morning),
            rule: Time.Zone.Rule = .init { _ in .utc }
        ) -> Language.Model.Meter.Memory {
            .init(allowance: .init(day: day, month: month), rule: rule, now: { now() })
        }

        @Test(.hang) func `a call reserves its bound before and settles with the reply's tokens after`()
            async throws
        {
            let memory = Self.memory()
            let script = Language.Model.Script(replies: [.init(text: "Hi.", tokens: 42)])
            let model = script.model.metered(by: memory.meter) { _ in 100 }
            let reply = try await model(Self.turn)
            #expect(reply.tokens == 42)
            let reservation = try Language.Model.Reservation(tokens: 100, day: Self.first)
            #expect(await memory.events == [.reserved(reservation), .settled(reservation, used: 42)])
            #expect(try await memory.count(day: Self.first) == 42)
            #expect(await script.turns == [Self.turn])
        }

        @Test(.hang) func `a failed call settles with the failure's tokens`() async throws {
            let memory = Self.memory()
            let script = Language.Model.Script([.failure(.init(.rejected("busy"), tokens: 7))])
            let model = script.model.metered(by: memory.meter) { _ in 100 }
            await #expect(throws: Language.Model.Error(.rejected("busy"), tokens: 7)) {
                try await model(Self.turn)
            }
            let reservation = try Language.Model.Reservation(tokens: 100, day: Self.first)
            #expect(await memory.events == [.reserved(reservation), .settled(reservation, used: 7)])
        }

        @Test(.hang) func `a call whose tokens are unknown settles with the bound`() async throws {
            let memory = Self.memory()
            let script = Language.Model.Script([
                .success(.init(text: "Hi.")), .failure(.init(.unreachable)),
            ])
            let model = script.model.metered(by: memory.meter) { _ in 100 }
            _ = try await model(Self.turn)
            await #expect(throws: Language.Model.Error(.unreachable)) { try await model(Self.turn) }
            let reservation = try Language.Model.Reservation(tokens: 100, day: Self.first)
            #expect(
                await memory.events == [
                    .reserved(reservation), .settled(reservation, used: 100),
                    .reserved(reservation), .settled(reservation, used: 100),
                ]
            )
            #expect(try await memory.count(day: Self.first) == 200)
        }

        @Test(.hang) func `a reservation settled with nothing is free again`() async throws {
            let memory = Self.memory(day: 100)
            #expect(await Language.Model.Laws.refund(memory.meter, 100))
            #expect(try await memory.count(day: Self.first) == 0)
        }

        @Test(.hang) func `a refused reservation makes no call`() async throws {
            let memory = Self.memory(day: 150)
            let script = Language.Model.Script(replies: [
                .init(text: "Hi.", tokens: 100), .init(text: "Again."),
            ])
            let model = script.model.metered(by: memory.meter) { _ in 100 }
            _ = try await model(Self.turn)
            await #expect(throws: Language.Model.Error(.refused(.day))) { try await model(Self.turn) }
            #expect(await script.turns.count == 1)
            #expect(await memory.events.last == .refused(100, .day))
        }

        @Test(.hang) func `the day and the month come from the instant`() async throws {
            let now = Now(Self.morning)
            let memory = Self.memory(day: 100, month: 250, at: now)
            let model = Language.Model.Script(replies: Array(repeating: .init(text: "Hi."), count: 5))
                .model
                .metered(by: memory.meter) { _ in 100 }
            _ = try await model(Self.turn)
            now.set(Self.night)
            await #expect(throws: Language.Model.Error(.refused(.day))) { try await model(Self.turn) }
            now.set(Self.tomorrow)
            _ = try await model(Self.turn)
            #expect(try await memory.count(day: Self.first) == 100)
            #expect(try await memory.count(day: Self.second) == 100)
            #expect(try await memory.count(month: Self.second) == 200)
            let third = try Calendar.Gregorian.Date(year: 2026, month: .december, day: 3)
            now.set(Self.tomorrow + 86_400)
            await #expect(throws: Language.Model.Error(.refused(.month))) { try await model(Self.turn) }
            #expect(await memory.count(day: third) == 0)
            now.set(Self.january)
            _ = try await model(Self.turn)
        }

        @Test(.hang) func `an instant past the last date of the calendar is refused, and makes no call`()
            async throws
        {
            let memory = Self.memory(at: Now(.max), rule: .init { _ in .seconds(3600) })
            let script = Language.Model.Script(replies: [.init(text: "Hi.")])
            let model = script.model.metered(by: memory.meter) { _ in 100 }
            await #expect(throws: Language.Model.Error(.refused(.calendar))) { try await model(Self.turn) }
            #expect(await script.turns.isEmpty)
        }

        @Test(.hang) func `the day follows the zone rule`() async throws {
            let memory = Self.memory(at: Now(Self.night), rule: .init { _ in .seconds(3600) })
            let model = Language.Model.Script(replies: [.init(text: "Hi.", tokens: 1)]).model
                .metered(by: memory.meter) { _ in 10 }
            _ = try await model(Self.turn)
            #expect(try await memory.count(day: Self.second) == 1)
            #expect(try await memory.count(day: Self.first) == 0)
        }
    }
}
