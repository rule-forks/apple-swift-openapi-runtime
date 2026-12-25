# apple-swift-openapi-runtime

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `apple/swift-openapi-runtime`. Not affiliated with `apple`.

The API of Apple's [swift-openapi-runtime](https://github.com/apple/swift-openapi-runtime) 1.13.4, the library that code from Swift OpenAPI Generator calls, over rule.codes' packages.

Code that is written or generated against Apple's library builds against this one when its manifest changes the lines below. The module is still `OpenAPIRuntime`, and Apple's own tests pass against it, unchanged.

| Apple's name | What gives it here |
|---|---|
| `HTTPRequest`, `HTTPResponse`, `HTTPFields` in the API | the fork [apple-swift-http-types](https://github.com/rule-forks/apple-swift-http-types), over rule.codes' [ietf-rfc-9110](https://github.com/rule-codes/ietf-rfc-9110) |
| `JSONLinesDeserializationSequence`, `JSONSequenceDeserializationSequence` | `Stream.Parts` of rule.codes' [stream](https://github.com/rule-codes/stream), which splits the bytes. That empty lines are kept, and that a sequence must begin with a record separator, are Apple's choices |
| Percent-encoding in paths, queries and forms | rule.codes' [ietf-rfc-3986](https://github.com/rule-codes/ietf-rfc-3986) |
| Which bytes the name of a part's header field may hold | the token rule of rule.codes' [ietf-rfc-9110](https://github.com/rule-codes/ietf-rfc-9110) |
| `CopyOnWriteBox` | `Ownership.Box` of rule.codes' [ownership](https://github.com/rule-codes/ownership) |
| The locks in `HTTPBody`, `MultipartBody` and `ISO8601DateTranscoder` | rule.codes' [lock](https://github.com/rule-codes/lock) |
| `Converter`, `UniversalClient`, `UniversalServer`, the transports, the middlewares, the errors, `HTTPBody` | Apple's code |
| The coder of parameter styles (`form`, `simple`, `deepObject`) | Apple's code: rule.codes has no package for the OpenAPI specification |
| Multipart bodies | Apple's code. rule.codes' [ietf-rfc-2046](https://github.com/rule-codes/ietf-rfc-2046) follows the RFC and accepts text before the first boundary; Apple refuses it, and Apple's tests check each state of its parser |
| Server-sent events | Apple's code. rule.codes' [whatwg-html](https://github.com/rule-codes/whatwg-html) follows the standard: it drops an event without data and names an event without a name `message`; Apple gives both as they came |
| The writers of JSON Lines and JSON sequences, `OpenAPIMIMEType`, `Content-Disposition`, the containers of untyped values, `Base64EncodedData`, dates | Apple's code, over Foundation |

```swift
// Apple's package
.package(url: "https://github.com/apple/swift-openapi-runtime", from: "1.13.4")
.product(name: "OpenAPIRuntime", package: "swift-openapi-runtime")

// This fork
.package(url: "https://github.com/rule-forks/apple-swift-openapi-runtime", branch: "main")
.product(name: "OpenAPIRuntime", package: "apple-swift-openapi-runtime")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. A transport such as Apple's swift-openapi-urlsession takes Apple's runtime and Apple's swift-http-types. The root package then sets two mirrors, and SwiftPM fetches the forks in their place:

```sh
swift package config set-mirror --original https://github.com/apple/swift-openapi-runtime --mirror https://github.com/rule-forks/apple-swift-openapi-runtime
swift package config set-mirror --original https://github.com/apple/swift-http-types --mirror https://github.com/rule-forks/apple-swift-http-types
```

A dependency that names a version of the upstream then takes this fork's `main` as well, because the root package names that branch. A scratch app on Linux with Swift 6.4.4 proved the dependency, product and mirror lines on 24 December 2026: with swift-openapi-generator 1.14.4 and swift-openapi-urlsession 1.4.0, its generated client and server build and give the same output over Apple's package and over this fork.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

The trait `FullFoundation` is on by default, as in Apple's package.

The fork's own tests, in `Fork Tests`, cover what Apple's tests do not reach: JSON Lines and JSON sequences cut at every byte, percent-encoding of every ASCII character, malformed percent-encoding, and copies of a box. They pass against Apple's 1.13.4 too.

`Tests/Same Input` gives Apple's library and this one the same input, made from a seed, through the parts that rule.codes' packages give here: percent-encoding in paths, queries, header fields and forms, the splitting of JSON Lines and JSON sequences, and the names of multipart header fields. `rule codes fork input` runs it.

No rule.codes package depends on this one.

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, documentation, tests and the code marked above as Apple's are Apple's and the SwiftOpenAPIGenerator project authors', under the Apache 2.0 licence in `LICENSE-APACHE`, with their notice in `NOTICE` and their contributors in `CONTRIBUTORS.txt`. Each file that comes from the upstream keeps its header, and a changed one says so.
