# language-model

Use this package when a program needs a language model and should not depend on which one: it states what the program needs as a contract, Language.Model, a value with one call that completes a Language.Model.Turn (the instructions, the entries so far and the tools offered) and gives a Language.Model.Reply (text, the tool uses the...

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/language-model", branch: "main")`
- `.product(name: "Language Model", package: "language-model")`
- `.product(name: "Language Model FoundationModels", package: "language-model")`, which needs `traits: ["FoundationModels"]` on the `.package` line
- `.product(name: "Language Model Test Support", package: "language-model")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Path` here has the same name as the one of mxcl/path.swift; to use both, write:

`.product(name: "Path", package: "path.swift", moduleAliases: ["Path": "MXPath"])`

Module `Path` here has the same name as the one of mxcl/swift-sh, and no alias is known to build both into one app.

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Language Model` (library)
- `Language Model FoundationModels` (library)
- `Language Model Test Support` (library)

## Traits

- `FoundationModels`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Language_Model

- `Language.Model` (struct)
- `Language.Model.Allowance` (struct)
- `Language.Model.Availability` (enum)
- `Language.Model.Availability.Reason` (enum)
- `Language.Model.Availability.Updates` (struct)
- `Language.Model.Availability.Updates.Element` (typealias)
- `Language.Model.Availability.Updates.Failure` (typealias)
- `Language.Model.Availability.Updates.Iterator` (struct)
- `Language.Model.Cause` (enum)
- `Language.Model.Entry` (enum)
- `Language.Model.Error` (struct)
- `Language.Model.Interface` (protocol)
- `Language.Model.Meter` (struct)
- `Language.Model.Meter.Error` (enum)
- `Language.Model.Meter.Interface` (protocol)
- `Language.Model.Name` (struct)
- `Language.Model.Parameter` (struct)
- `Language.Model.Pieces` (struct)
- `Language.Model.Pieces.Element` (typealias)
- `Language.Model.Pieces.Failure` (typealias)
- `Language.Model.Pieces.Iterator` (struct)
- `Language.Model.Pieces.Iterator.Element` (typealias)
- `Language.Model.Pieces.Iterator.Failure` (typealias)
- `Language.Model.Pieces.Next` (typealias)
- `Language.Model.Reply` (struct)
- `Language.Model.Reservation` (struct)
- `Language.Model.Result` (struct)
- `Language.Model.Step` (enum)
- `Language.Model.Tokens` (struct)
- `Language.Model.Tool` (struct)
- `Language.Model.Turn` (struct)
- `Language.Model.Use` (struct)

### Language_Model_Test_Support

- `Language.Model.Laws` (enum)
- `Language.Model.Script` (class)

## Operations

### `Language.Model`

- `callAsFunction(_:)`
- `stream(_:)`
- `availabilities()`

### `Language.Model.Meter`

- `reserve(_:)`
- `settle(_:used:)`

## Laws

- `Language.Model.Laws.agreement(_:_:)`
- `Language.Model.Laws.end(_:_:)`
- `Language.Model.Laws.tokens(_:_:)`
