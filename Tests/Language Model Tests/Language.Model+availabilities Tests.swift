import Language_Model
import Language_Model_Test_Support
import Testing

extension Language.Model {
    @Suite struct `availabilities Tests` {
        static func first(of model: Language.Model) async -> Language.Model.Availability? {
            var iterator = model.availabilities().makeAsyncIterator()
            return await iterator.next()
        }

        @Test(
            .timeLimit(.minutes(1)),
            arguments: [
                Language.Model.Availability.available,
                .unavailable(.off),
                .unavailable(.preparing),
                .unavailable(.ineligible),
            ]
        )
        func `the double holds each state`(availability: Language.Model.Availability) async {
            let script = Language.Model.Script(replies: [], availability: availability)
            #expect(await Self.first(of: script.model) == availability)
        }

        @Test(.timeLimit(.minutes(1))) func `a change is reported after the state before it`() async {
            let script = Language.Model.Script(replies: [], availability: .unavailable(.preparing))
            var iterator = script.model.availabilities().makeAsyncIterator()
            #expect(await iterator.next() == .unavailable(.preparing))
            await script.change(to: .available)
            #expect(await iterator.next() == .available)
            #expect(await script.availability == .available)
        }

        @Test(.timeLimit(.minutes(1))) func `a model from a closure alone is available, once`() async {
            let model = Language.Model { _ throws(Language.Model.Error) in .init(text: "Hi.") }
            var iterator = model.availabilities().makeAsyncIterator()
            #expect(await iterator.next() == .available)
            #expect(await iterator.next() == nil)
        }

        @Test(.timeLimit(.minutes(1))) func `a model from a stream alone is available, once`() async {
            let model = Language.Model(stream: { _ in .one { () async throws(Language.Model.Error) in .init(text: "Hi.") } })
            var iterator = model.availabilities().makeAsyncIterator()
            #expect(await iterator.next() == .available)
            #expect(await iterator.next() == nil)
        }

        @Test(.timeLimit(.minutes(1))) func `metering keeps the model's availability`() async {
            let script = Language.Model.Script(replies: [], availability: .unavailable(.off))
            let meter = Language.Model.Meter(
                reserve: { _ throws(Language.Model.Meter.Error) in throw .day },
                settle: { _ in }
            )
            #expect(await Self.first(of: script.model.metered(by: meter) { _ in 1 }) == .unavailable(.off))
        }
    }
}
