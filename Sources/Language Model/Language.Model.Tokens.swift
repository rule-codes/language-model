public import Language
public import Cardinal

extension Language.Model {
    /// A count of tokens.
    public struct Tokens: Sendable, Hashable, Comparable {
        public var count: Cardinal

        public init(_ count: Cardinal) {
            self.count = count
        }
    }
}

extension Language.Model.Tokens: ExpressibleByIntegerLiteral {
    public init(integerLiteral value: UInt) {
        self.init(Cardinal(value))
    }
}

extension Language.Model.Tokens {
    public static var zero: Self { Self(.zero) }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.count < rhs.count
    }

    /// The sum; it stops at the largest count instead of overflowing.
    public static func + (lhs: Self, rhs: Self) -> Self {
        Self(lhs.count.add.saturating(rhs.count))
    }

    public static func += (lhs: inout Self, rhs: Self) {
        lhs = lhs + rhs
    }

    /// What is left of `self` after `other`, and zero when `other` is more.
    public func less(_ other: Self) -> Self {
        Self(count.subtract.saturating(other.count))
    }
}

extension Language.Model.Tokens: CustomStringConvertible {
    public var description: String { count.description }
}
