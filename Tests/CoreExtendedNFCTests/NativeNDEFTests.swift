@testable import CoreExtendedNFC
import CoreNFC
import Foundation
import Testing

struct NativeNDEFTests {
    @Test func nativeRoundTrip() throws {
        let message = NDEFMessage(records: [.text("Hello 世界"), .uri("https://example.com"), .mime(type: "application/octet-stream", data: Data([1, 2, 3]))])
        let native = try NativeNDEFAdapter.encode(message)
        #expect(native.length == (try message.validatedData().count))
        #expect(try NativeNDEFAdapter.decode(native) == message)
    }

    @Test func statusCapacity() {
        #expect(NDEFTagStatus.unsupported.capacity == 0)
        #expect(NDEFTagStatus.readOnly(capacity: 144).capacity == 144)
        #expect(NDEFTagStatus.readWrite(capacity: 144).capacity == 144)
    }

    @Test func rejectsEmptyWrite() {
        #expect(throws: NFCError.self) { _ = try NativeNDEFAdapter.encode(NDEFMessage(records: [])) }
    }
}
