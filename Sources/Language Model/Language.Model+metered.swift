extension Language.Model {
    /// This model, metered: every call reserves `bound(turn)` on `meter` first, and settles after.
    ///
    /// A call that the meter refuses is not made, and fails with `.refused`. A call that replies settles
    /// with the reply's tokens; a call that fails settles with the failure's tokens. When the model does
    /// not report them, the call settles with the bound it reserved, the estimate that never undercounts.
    public func metered(
        by meter: Language.Model.Meter,
        bound: @escaping @Sendable (Language.Model.Turn) -> Language.Model.Tokens
    ) -> Language.Model {
        Language.Model { input throws(Language.Model.Error) in
            let reservation: Language.Model.Meter.Reservation
            do throws(Language.Model.Meter.Refusal) {
                reservation = try await meter.reserve(bound(input.turn))
            } catch {
                throw Language.Model.Error(.refused(error))
            }
            do throws(Language.Model.Error) {
                let reply = try await self(input.turn)
                await meter.settle(reservation, used: reply.tokens ?? reservation.tokens)
                return reply
            } catch {
                await meter.settle(reservation, used: error.tokens ?? reservation.tokens)
                throw error
            }
        }
    }
}
