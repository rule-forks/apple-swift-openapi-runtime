// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftOpenAPIGenerator open source project
//
// Copyright (c) 2023 Apple Inc. and the SwiftOpenAPIGenerator project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftOpenAPIGenerator project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule-forks from the original. The changes are in the history of this repository.

import HTTPTypes

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

struct MultipartBodyRequirements: Sendable, Hashable {

    var allowsUnknownParts: Bool

    var requiredExactlyOncePartNames: Set<String>

    var requiredAtLeastOncePartNames: Set<String>

    var atMostOncePartNames: Set<String>

    var zeroOrMoreTimesPartNames: Set<String>
}

struct MultipartValidationSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == MultipartRawPart {

    var upstream: Upstream

    var requirements: MultipartBodyRequirements
}

extension MultipartValidationSequence: AsyncSequence {

    typealias Element = MultipartRawPart

    func makeAsyncIterator() -> Iterator {
        Iterator(upstream: upstream.makeAsyncIterator(), requirements: requirements)
    }

    struct Iterator: AsyncIteratorProtocol {

        var upstream: Upstream.AsyncIterator

        var validator: Validator

        init(upstream: Upstream.AsyncIterator, requirements: MultipartBodyRequirements) {
            self.upstream = upstream
            self.validator = .init(requirements: requirements)
        }

        @concurrent mutating func next() async throws -> Element? { try await validator.next(upstream.next()) }
    }
}

extension MultipartValidationSequence {

    struct StateMachine {

        struct State: Hashable {

            let allowsUnknownParts: Bool

            let exactlyOncePartNames: Set<String>

            let atLeastOncePartNames: Set<String>

            let atMostOncePartNames: Set<String>

            let zeroOrMoreTimesPartNames: Set<String>

            var remainingExactlyOncePartNames: Set<String>

            var remainingAtLeastOncePartNames: Set<String>

            var remainingAtMostOncePartNames: Set<String>
        }

        private(set) var state: State

        init(
            allowsUnknownParts: Bool,
            requiredExactlyOncePartNames: Set<String>,
            requiredAtLeastOncePartNames: Set<String>,
            atMostOncePartNames: Set<String>,
            zeroOrMoreTimesPartNames: Set<String>
        ) {
            self.state = .init(
                allowsUnknownParts: allowsUnknownParts,
                exactlyOncePartNames: requiredExactlyOncePartNames,
                atLeastOncePartNames: requiredAtLeastOncePartNames,
                atMostOncePartNames: atMostOncePartNames,
                zeroOrMoreTimesPartNames: zeroOrMoreTimesPartNames,
                remainingExactlyOncePartNames: requiredExactlyOncePartNames,
                remainingAtLeastOncePartNames: requiredAtLeastOncePartNames,
                remainingAtMostOncePartNames: atMostOncePartNames
            )
        }

        enum ActionError: Hashable {

            case missingRequiredParts(expectedExactlyOnce: Set<String>, expectedAtLeastOnce: Set<String>)

            case receivedUnnamedPart

            case receivedUnknownPart(String)

            case receivedMultipleValuesForSingleValuePart(String)
        }

        enum NextAction: Hashable {

            case returnNil

            case emitError(ActionError)

            case emitPart(MultipartRawPart)
        }

        mutating func next(_ part: MultipartRawPart?) -> NextAction {
            guard let part else {
                guard state.remainingExactlyOncePartNames.isEmpty && state.remainingAtLeastOncePartNames.isEmpty else {
                    return .emitError(
                        .missingRequiredParts(
                            expectedExactlyOnce: state.remainingExactlyOncePartNames,
                            expectedAtLeastOnce: state.remainingAtLeastOncePartNames
                        )
                    )
                }
                return .returnNil
            }
            guard let name = part.name else {
                guard state.allowsUnknownParts else { return .emitError(.receivedUnnamedPart) }
                return .emitPart(part)
            }
            if state.remainingExactlyOncePartNames.contains(name) {
                state.remainingExactlyOncePartNames.remove(name)
                return .emitPart(part)
            }
            if state.remainingAtLeastOncePartNames.contains(name) {
                state.remainingAtLeastOncePartNames.remove(name)
                return .emitPart(part)
            }
            if state.remainingAtMostOncePartNames.contains(name) {
                state.remainingAtMostOncePartNames.remove(name)
                return .emitPart(part)
            }
            if state.exactlyOncePartNames.contains(name) || state.atMostOncePartNames.contains(name) {
                return .emitError(.receivedMultipleValuesForSingleValuePart(name))
            }
            if state.atLeastOncePartNames.contains(name) { return .emitPart(part) }
            if state.zeroOrMoreTimesPartNames.contains(name) { return .emitPart(part) }
            guard state.allowsUnknownParts else { return .emitError(.receivedUnknownPart(name)) }
            return .emitPart(part)
        }
    }
}

extension MultipartValidationSequence {

    struct Validator {

        private var stateMachine: StateMachine
        init(requirements: MultipartBodyRequirements) {
            self.stateMachine = .init(
                allowsUnknownParts: requirements.allowsUnknownParts,
                requiredExactlyOncePartNames: requirements.requiredExactlyOncePartNames,
                requiredAtLeastOncePartNames: requirements.requiredAtLeastOncePartNames,
                atMostOncePartNames: requirements.atMostOncePartNames,
                zeroOrMoreTimesPartNames: requirements.zeroOrMoreTimesPartNames
            )
        }

        @concurrent mutating func next(_ part: MultipartRawPart?) async throws -> MultipartRawPart? {
            switch stateMachine.next(part) {
            case .returnNil: return nil
            case .emitPart(let outPart): return outPart
            case .emitError(let error): throw ValidatorError(error: error)
            }
        }
    }
}

extension MultipartValidationSequence {

    struct ValidatorError: Swift.Error, LocalizedError, CustomStringConvertible {

        var error: StateMachine.ActionError

        var description: String {
            switch error {
            case .missingRequiredParts(let expectedExactlyOnce, let expectedAtLeastOnce):
                let allSorted = expectedExactlyOnce.union(expectedAtLeastOnce).sorted()
                return "Missing required parts: \(allSorted.joined(separator: ", "))."

            case .receivedUnnamedPart:
                return
                    "Received an unnamed part, which is disallowed in the OpenAPI document using \"additionalProperties: false\"."

            case .receivedUnknownPart(let name):
                return
                    "Received an unknown part '\(name)', which is disallowed in the OpenAPI document using \"additionalProperties: false\"."

            case .receivedMultipleValuesForSingleValuePart(let name):
                return
                    "Received more than one value of the part '\(name)', but according to the OpenAPI document this part can only appear at most once."
            }
        }

        var errorDescription: String? { description }
    }
}
