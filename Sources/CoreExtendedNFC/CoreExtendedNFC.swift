import Foundation

/// CoreExtendedNFC — high-level API for NFC tag operations on iOS.
///
/// Provides card identification, command construction, memory models,
/// and dump/restore orchestration on top of CoreNFC's RF transport.
public enum CoreExtendedNFC {
    /// Scan for any NFC tag, identify it, and return card info + transport.
    ///
    /// The returned ``NFCSessionManager`` keeps the NFC session alive.
    /// Call ``NFCSessionManager/invalidate()`` when you are done with the transport.
    ///
    /// - Throws: ``NFCError``. When the user dismisses the NFC sheet or the calling task
    ///   is cancelled, the error's ``Swift/Error/isNFCCancellation`` is `true`; apps
    ///   usually stay silent then.
    ///
    /// - Parameters:
    ///   - pollingTargets: Which tag technologies to poll for (default: all of them).
    ///     Narrow it, for example to `[.iso14443]`, to keep other tag types from
    ///     being detected.
    ///   - message: The alert message shown during NFC scanning.
    ///   - manager: The session manager that runs the scan. Pass your own instance,
    ///     or a subclass, to customize the session; it is returned unchanged.
    public static func scan(
        pollingTargets: [NFCSessionManager.PollingTarget] = [.all],
        message: String? = nil,
        manager: NFCSessionManager = NFCSessionManager()
    ) async throws -> (CardInfo, any NFCTagTransport, NFCSessionManager) {
        let (info, transport) = try await manager.scan(for: pollingTargets, message: message)

        do {
            let refinedInfo = try await refineCardInfo(info, transport: transport)
            manager.setAlertMessage(String(localized: "Detected \(refinedInfo.type.description)", bundle: .module))
            return (refinedInfo, transport, manager)
        } catch {
            // Never leave the system NFC sheet open when the caller gets no manager back.
            throw manager.invalidateAfterFailure(error)
        }
    }

    /// Scan and automatically dump the card's full memory.
    ///
    /// - Parameters:
    ///   - pollingTargets: Which tag technologies to poll for (default: all of them).
    ///   - message: The alert message shown during NFC scanning.
    ///   - manager: The session manager that runs the scan. Pass your own instance,
    ///     or a subclass, to customize the session. It is invalidated before returning.
    public static func scanAndDump(
        pollingTargets: [NFCSessionManager.PollingTarget] = [.all],
        message: String? = nil,
        manager: NFCSessionManager = NFCSessionManager()
    ) async throws -> (CardInfo, MemoryDump) {
        let (info, transport, manager) = try await scan(
            pollingTargets: pollingTargets,
            message: message,
            manager: manager
        )

        // Non-operable cards (Classic, etc.) — return identification only
        guard info.type.isOperableOnIOS else {
            manager.invalidate()
            return (info, MemoryDump(cardInfo: info))
        }

        do {
            manager.setAlertMessage(String(localized: "Reading...", bundle: .module))
            let dump = try await dumpCard(info: info, transport: transport)
            manager.setAlertMessage(String(localized: "Done", bundle: .module))
            manager.invalidate()
            return (info, dump)
        } catch {
            throw manager.invalidateAfterFailure(error)
        }
    }

    /// Refine a coarse scan classification using family-specific probes.
    public static func refineCardInfo(
        _ info: CardInfo,
        transport: any NFCTagTransport
    ) async throws -> CardInfo {
        let refined = try await CardInfoRefiner.refine(info, transport: transport)
        if refined.type != info.type {
            NFCLog.info("Refined \(info.type.description) → \(refined.type.description)", source: "Core")
        }
        return refined
    }

}
