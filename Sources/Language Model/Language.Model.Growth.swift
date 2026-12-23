import Language

extension Language.Model {
    package struct Growth {
        var given = ""
        var whole = ""

        package init() {}
    }
}

extension Language.Model.Growth {
    package mutating func piece(from whole: String) -> String? {
        self.whole = whole
        guard let rest = rest(of: whole), !rest.isEmpty else { return nil }
        given = whole
        return rest
    }

    package func rest(of whole: String) -> String? {
        guard whole.utf8.starts(with: given.utf8) else { return nil }
        return String(decoding: whole.utf8.dropFirst(given.utf8.count), as: UTF8.self)
    }

    package var isWhole: Bool { given == whole }
}
