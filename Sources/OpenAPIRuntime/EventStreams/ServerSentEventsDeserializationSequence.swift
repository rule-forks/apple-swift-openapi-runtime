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

#if canImport(FoundationEssentials)
    public import FoundationEssentials
#else
    public import Foundation
#endif

public struct ServerSentEventsDeserializationSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == ArraySlice<UInt8> {

    private let upstream: Upstream

    private let predicate: @Sendable (ArraySlice<UInt8>) -> Bool

    public init(upstream: Upstream, while predicate: @escaping @Sendable (ArraySlice<UInt8>) -> Bool) {
        self.upstream = upstream
        self.predicate = predicate
    }
}

extension ServerSentEventsDeserializationSequence: AsyncSequence {

    public typealias Element = ServerSentEvent

    public struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == ArraySlice<UInt8> {

        var upstream: UpstreamIterator

        var stateMachine: StateMachine

        init(upstream: UpstreamIterator, while predicate: @escaping ((ArraySlice<UInt8>) -> Bool)) {
            self.upstream = upstream
            self.stateMachine = .init(while: predicate)
        }

        @concurrent public mutating func next() async throws -> ServerSentEvent? {
            while true {
                switch stateMachine.next() {
                case .returnNil: return nil
                case .emitEvent(let event): return event
                case .noop: continue

                case .needsMore:
                    let value = try await upstream.next()
                    switch stateMachine.receivedValue(value) {
                    case .returnNil: return nil
                    case .noop: continue
                    }
                }
            }
        }
    }

    public func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator(), while: predicate)
    }
}

@available(*, unavailable) extension ServerSentEventsDeserializationSequence.Iterator: Sendable {}

extension AsyncSequence where Element == ArraySlice<UInt8>, Self: Sendable {

    public func asDecodedServerSentEvents(
        while predicate: @escaping @Sendable (ArraySlice<UInt8>) -> Bool = { _ in true }
    ) -> ServerSentEventsDeserializationSequence<ServerSentEventsLineDeserializationSequence<Self>> {
        .init(upstream: ServerSentEventsLineDeserializationSequence(upstream: self), while: predicate)
    }
    #if compiler(>=6.2)
        @abi(
            func asDecodedServerSentEventsWithJSONData<JSONDataType: Decodable>(
                of eventType: JSONDataType.Type,
                decoder: JSONDecoder,
                while predicate: @escaping @Sendable (ArraySlice<UInt8>) -> Bool
            ) -> AsyncThrowingMapSequence<
                ServerSentEventsDeserializationSequence<ServerSentEventsLineDeserializationSequence<Self>>,
                ServerSentEventWithJSONData<JSONDataType>
            >
        )
    #endif
    @preconcurrency
    public func asDecodedServerSentEventsWithJSONData<JSONDataType: Decodable & _OpenAPIRuntimeSendableMetatype>(
        of dataType: JSONDataType.Type = JSONDataType.self,
        decoder: JSONDecoder = .init(),
        while predicate: @escaping @Sendable (ArraySlice<UInt8>) -> Bool = { _ in true }
    ) -> AsyncThrowingMapSequence<
        ServerSentEventsDeserializationSequence<ServerSentEventsLineDeserializationSequence<Self>>,
        ServerSentEventWithJSONData<JSONDataType>
    > {
        asDecodedServerSentEvents(while: predicate)
            .map { @concurrent event in
                ServerSentEventWithJSONData(
                    event: event.event,
                    data: try event.data.flatMap { stringData in
                        try decoder.decode(JSONDataType.self, from: Data(stringData.utf8))
                    },
                    id: event.id,
                    retry: event.retry
                )
            }
    }
}

extension ServerSentEventsDeserializationSequence.Iterator {

    struct StateMachine {

        enum State {

            case accumulatingEvent(ServerSentEvent, buffer: [ArraySlice<UInt8>], predicate: (ArraySlice<UInt8>) -> Bool)

            case finished

            case mutating
        }

        private(set) var state: State

        init(while predicate: @escaping (ArraySlice<UInt8>) -> Bool) {
            self.state = .accumulatingEvent(.init(), buffer: [], predicate: predicate)
        }

        enum NextAction {

            case returnNil

            case emitEvent(ServerSentEvent)

            case needsMore

            case noop
        }

        mutating func next() -> NextAction {
            switch state {
            case .accumulatingEvent(var event, var buffer, let predicate):
                guard let line = buffer.first else { return .needsMore }
                state = .mutating
                buffer.removeFirst()
                if line.isEmpty {
                    if event.data?.hasSuffix("\n") ?? false { event.data?.removeLast() }
                    if let data = event.data, !predicate(ArraySlice(data.utf8)) {
                        state = .finished
                        return .returnNil
                    }
                    state = .accumulatingEvent(.init(), buffer: buffer, predicate: predicate)
                    return .emitEvent(event)
                }
                if line.first == ASCII.colon {
                    state = .accumulatingEvent(event, buffer: buffer, predicate: predicate)
                    return .noop
                }
                let field: String
                let value: String?
                if let indexOfFirstColon = line.firstIndex(of: ASCII.colon) {
                    field = String(decoding: line[..<indexOfFirstColon], as: UTF8.self)
                    let valueBytes = line[line.index(after: indexOfFirstColon)...]
                    let resolvedValueBytes: ArraySlice<UInt8>
                    if valueBytes.isEmpty {
                        resolvedValueBytes = []
                    } else if valueBytes.first == ASCII.space {
                        resolvedValueBytes = valueBytes.dropFirst()
                    } else {
                        resolvedValueBytes = valueBytes
                    }
                    value = String(decoding: resolvedValueBytes, as: UTF8.self)
                } else {
                    field = String(decoding: line, as: UTF8.self)
                    value = nil
                }
                guard let value else {
                    state = .accumulatingEvent(event, buffer: buffer, predicate: predicate)
                    return .noop
                }
                switch field {
                case "event": event.event = value

                case "data":
                    var data = event.data ?? ""
                    data.append(value)
                    data.append("\n")
                    event.data = data

                case "id": event.id = value

                case "retry":
                    if let retry = Int64(value) {
                        event.retry = retry
                    } else {
                        fallthrough
                    }

                default:
                    state = .accumulatingEvent(event, buffer: buffer, predicate: predicate)
                    return .noop
                }
                state = .accumulatingEvent(event, buffer: buffer, predicate: predicate)
                return .noop

            case .finished: return .returnNil
            case .mutating: preconditionFailure("Invalid state")
            }
        }

        enum ReceivedValueAction {

            case returnNil

            case noop
        }

        mutating func receivedValue(_ value: ArraySlice<UInt8>?) -> ReceivedValueAction {
            switch state {
            case .accumulatingEvent(let event, var buffer, let predicate):
                guard let value else {
                    state = .finished
                    return .returnNil
                }
                state = .mutating
                buffer.append(value)
                state = .accumulatingEvent(event, buffer: buffer, predicate: predicate)
                return .noop

            case .finished, .mutating: preconditionFailure("Invalid state")
            }
        }
    }
}

public struct ServerSentEventsLineDeserializationSequence<Upstream: AsyncSequence & Sendable>: Sendable
where Upstream.Element == ArraySlice<UInt8> {

    private let upstream: Upstream

    public init(upstream: Upstream) { self.upstream = upstream }
}

extension ServerSentEventsLineDeserializationSequence: AsyncSequence {

    public typealias Element = ArraySlice<UInt8>

    public struct Iterator<UpstreamIterator: AsyncIteratorProtocol>: AsyncIteratorProtocol
    where UpstreamIterator.Element == Element {

        var upstream: UpstreamIterator

        var stateMachine: StateMachine = .init()

        @concurrent public mutating func next() async throws -> ArraySlice<UInt8>? {
            while true {
                switch stateMachine.next() {
                case .returnNil: return nil
                case .emitLine(let line): return line
                case .noop: continue

                case .needsMore:
                    let value = try await upstream.next()
                    switch stateMachine.receivedValue(value) {
                    case .returnNil: return nil
                    case .emitLine(let line): return line
                    case .noop: continue
                    }
                }
            }
        }
    }

    public func makeAsyncIterator() -> Iterator<Upstream.AsyncIterator> {
        Iterator(upstream: upstream.makeAsyncIterator())
    }
}

@available(*, unavailable) extension ServerSentEventsLineDeserializationSequence.Iterator: Sendable {}

extension ServerSentEventsLineDeserializationSequence.Iterator {

    struct StateMachine {

        enum State {

            case waitingForEndOfLine(buffer: [UInt8])

            case consumedCR(buffer: [UInt8])

            case finished

            case mutating
        }

        private(set) var state: State

        init() { self.state = .waitingForEndOfLine(buffer: []) }

        enum NextAction {

            case returnNil

            case emitLine(ArraySlice<UInt8>)

            case needsMore

            case noop
        }

        mutating func next() -> NextAction {
            switch state {
            case .waitingForEndOfLine(var buffer):
                switch buffer.matchOfOneOf(first: ASCII.lf, second: ASCII.cr) {
                case .noMatch: return .needsMore

                case .first(let index):
                    state = .mutating
                    let line = buffer[..<index]
                    buffer.removeSubrange(...index)
                    state = .waitingForEndOfLine(buffer: buffer)
                    return .emitLine(line)

                case .second(let index):
                    state = .mutating
                    let line = buffer[..<index]
                    buffer.removeSubrange(...index)
                    state = .consumedCR(buffer: buffer)
                    return .emitLine(line)
                }

            case .consumedCR(var buffer):
                guard !buffer.isEmpty else { return .needsMore }
                state = .mutating
                if buffer.first == ASCII.lf { buffer.removeFirst() }
                state = .waitingForEndOfLine(buffer: buffer)
                return .noop

            case .finished: return .returnNil
            case .mutating: preconditionFailure("Invalid state")
            }
        }

        enum ReceivedValueAction {

            case returnNil

            case emitLine(ArraySlice<UInt8>)

            case noop
        }

        mutating func receivedValue(_ value: ArraySlice<UInt8>?) -> ReceivedValueAction {
            switch state {
            case .waitingForEndOfLine(var buffer):
                guard let value else {
                    let line = ArraySlice(buffer)
                    buffer = []
                    state = .finished
                    return line.isEmpty ? .returnNil : .emitLine(line)
                }
                state = .mutating
                buffer.append(contentsOf: value)
                state = .waitingForEndOfLine(buffer: buffer)
                return .noop

            case .consumedCR(var buffer):
                guard let value else {
                    let line = ArraySlice(buffer)
                    buffer = []
                    state = .finished
                    return line.isEmpty ? .returnNil : .emitLine(line)
                }
                state = .mutating
                buffer.append(contentsOf: value)
                state = .consumedCR(buffer: buffer)
                return .noop

            case .finished, .mutating: preconditionFailure("Invalid state")
            }
        }
    }
}
