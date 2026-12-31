import CoreNFC
import Foundation

/// Standard NDEF capabilities, independent of the chip's memory layout.
public enum NDEFTagStatus: Sendable, Equatable {
    case unsupported
    case readOnly(capacity: Int)
    case readWrite(capacity: Int)

    public var capacity: Int {
        switch self {
        case .unsupported: 0
        case let .readOnly(capacity), let .readWrite(capacity): capacity
        }
    }
}

/// Native CoreNFC NDEF operations for an already connected tag.
/// Does not format tags or fall back to raw writes.
public protocol NDEFTagTransporting: NFCTagTransport {
    func queryNDEFStatus() async throws -> NDEFTagStatus
    func readNativeNDEF() async throws -> NDEFMessage?
    func writeNativeNDEF(_ message: NDEFMessage) async throws
}

struct NativeNDEFAdapter {
    let tag: any NFCNDEFTag
    let monitor: SessionTerminationMonitor?

    func status() async throws -> NDEFTagStatus {
        try Task.checkCancellation()
        let (status, capacity) = try await withNFCErrorMapping(monitor) {
            try await tag.queryNDEFStatus()
        }
        try Task.checkCancellation()
        switch status {
        case .notSupported: return .unsupported
        case .readOnly: return .readOnly(capacity: capacity)
        case .readWrite: return .readWrite(capacity: capacity)
        @unknown default: return .unsupported
        }
    }

    func read() async throws -> NDEFMessage? {
        try Task.checkCancellation()
        let message: NDEFMessage? = try await withNFCErrorMapping(monitor) {
            try await withCheckedThrowingContinuation { continuation in
                tag.readNDEF { message, error in
                    if let readerError = error as? NFCReaderError, readerError.code == .ndefReaderSessionErrorZeroLengthMessage {
                        continuation.resume(returning: nil)
                    } else if let error {
                        continuation.resume(throwing: error)
                    } else {
                        do { continuation.resume(returning: try message.map(Self.decode)) }
                        catch { continuation.resume(throwing: error) }
                    }
                }
            }
        }
        try Task.checkCancellation()
        return message
    }

    static func decode(_ native: NFCNDEFMessage) throws -> NDEFMessage {
        let records = try native.records.map { record in
            guard let format = NDEFTypeNameFormat(rawValue: record.typeNameFormat.rawValue) else {
                throw NFCError.invalidParameter("Unknown native NDEF record format")
            }
            return NDEFRecord(typeNameFormat: format, type: record.type, identifier: record.identifier, payload: record.payload)
        }
        return NDEFMessage(records: records)
    }

    static func encode(_ message: NDEFMessage) throws -> NFCNDEFMessage {
        _ = try message.validatedData()
        let records = try message.records.map { record in
            guard let format = NFCTypeNameFormat(rawValue: record.typeNameFormat.rawValue) else {
                throw NFCError.invalidParameter("Unsupported native NDEF record format")
            }
            return NFCNDEFPayload(format: format, type: record.type, identifier: record.identifier, payload: record.payload)
        }
        return NFCNDEFMessage(records: records)
    }

    func write(_ message: NDEFMessage) async throws {
        let native = try Self.encode(message)
        switch try await status() {
        case .unsupported: throw NFCError.tagNotNDEFFormatted
        case .readOnly: throw NFCError.tagLocked
        case let .readWrite(capacity):
            guard native.length <= capacity else {
                throw NFCError.ndefCapacityExceeded(required: native.length, capacity: capacity)
            }
        }
        try Task.checkCancellation()
        try await withNFCErrorMapping(monitor) { try await tag.writeNDEF(native) }
    }
}

extension MiFareTransport: NDEFTagTransporting {
    private var nativeNDEF: NativeNDEFAdapter { .init(tag: tag, monitor: terminationMonitor) }
    public func queryNDEFStatus() async throws -> NDEFTagStatus { try await nativeNDEF.status() }
    public func readNativeNDEF() async throws -> NDEFMessage? { try await nativeNDEF.read() }
    public func writeNativeNDEF(_ message: NDEFMessage) async throws { try await nativeNDEF.write(message) }
}

extension ISO7816Transport: NDEFTagTransporting {
    private var nativeNDEF: NativeNDEFAdapter { .init(tag: tag, monitor: terminationMonitor) }
    public func queryNDEFStatus() async throws -> NDEFTagStatus { try await nativeNDEF.status() }
    public func readNativeNDEF() async throws -> NDEFMessage? { try await nativeNDEF.read() }
    public func writeNativeNDEF(_ message: NDEFMessage) async throws { try await nativeNDEF.write(message) }
}

extension ISO15693Transport: NDEFTagTransporting {
    private var nativeNDEF: NativeNDEFAdapter { .init(tag: tag, monitor: terminationMonitor) }
    public func queryNDEFStatus() async throws -> NDEFTagStatus { try await nativeNDEF.status() }
    public func readNativeNDEF() async throws -> NDEFMessage? { try await nativeNDEF.read() }
    public func writeNativeNDEF(_ message: NDEFMessage) async throws { try await nativeNDEF.write(message) }
}

extension FeliCaTransport: NDEFTagTransporting {
    private var nativeNDEF: NativeNDEFAdapter { .init(tag: tag, monitor: terminationMonitor) }
    public func queryNDEFStatus() async throws -> NDEFTagStatus { try await nativeNDEF.status() }
    public func readNativeNDEF() async throws -> NDEFMessage? { try await nativeNDEF.read() }
    public func writeNativeNDEF(_ message: NDEFMessage) async throws { try await nativeNDEF.write(message) }
}
