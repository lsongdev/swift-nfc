import CoreExtendedNFC
import Foundation

extension CoreExtendedNFC {
    // MARK: - Passport / eMRTD

    /// Read data groups from an electronic passport or ID card.
    ///
    /// Performs BAC authentication using the MRZ key, then reads and parses
    /// the requested data groups from the chip.
    ///
    /// - Parameters:
    ///   - mrzKey: The MRZ key string (use ``MRZKeyGenerator/computeMRZKey(documentNumber:dateOfBirth:dateOfExpiry:)``).
    ///   - dataGroups: Which data groups to read (default: EF.COM, DG1, DG2, EF.SOD).
    ///   - message: The alert message shown during NFC scanning.
    ///   - manager: The session manager that runs the scan. Pass your own instance,
    ///     or a subclass, to customize the session. It is invalidated before returning.
    ///   - onProgress: Called with each progress message, which is also shown on the NFC sheet.
    /// - Returns: A ``PassportModel`` with all parsed data.
    /// - Throws: ``NFCError``. When the user dismisses the NFC sheet or the calling task
    ///   is cancelled, the error's ``Swift/Error/isNFCCancellation`` is `true`; apps
    ///   usually stay silent then.
    public static func readPassport(
        mrzKey: String,
        dataGroups: [DataGroupId] = [.com, .dg1, .dg2, .sod],
        performActiveAuth: Bool = true,
        trustAnchorsDER: [Data] = [],
        message: String? = nil,
        manager: NFCSessionManager = NFCSessionManager(),
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async throws -> PassportModel {
        let (_, transport) = try await manager.scan(for: [.iso14443], message: message ?? String(localized: "Hold your iPhone near your passport", bundle: coreNFCResourceBundle))

        do {
            let passport = try await readPassport(
                transport: transport,
                mrzKey: mrzKey,
                dataGroups: dataGroups,
                performActiveAuth: performActiveAuth,
                trustAnchorsDER: trustAnchorsDER,
                onProgress: { msg in
                    manager.setAlertMessage(msg)
                    onProgress?(msg)
                }
            )
            // A lost session gives a partial passport. When the user ended it, nothing is returned.
            if manager.wasCanceledByUser { throw NFCError.userCanceled }
            manager.setAlertMessage(String(localized: "Done", bundle: coreNFCResourceBundle))
            manager.invalidate()
            return passport
        } catch {
            throw manager.invalidateAfterFailure(error)
        }
    }

    /// Read data groups from an electronic passport or ID card over a transport you
    /// already hold, for example one returned by ``scan(pollingTargets:message:manager:)``.
    ///
    /// Runs the same workflow as ``readPassport(mrzKey:dataGroups:performActiveAuth:trustAnchorsDER:message:manager:onProgress:)``
    /// (EF.CardAccess, PACE or BAC, data groups, passive and Active Authentication) but
    /// neither starts nor ends an NFC session: updating the NFC sheet and invalidating
    /// the session are up to the caller.
    ///
    /// - Parameters:
    ///   - transport: A connected ISO 14443 (ISO 7816) transport to the document's chip.
    ///   - mrzKey: The MRZ key string (use ``MRZKeyGenerator/computeMRZKey(documentNumber:dateOfBirth:dateOfExpiry:)``).
    ///   - dataGroups: Which data groups to read (default: EF.COM, DG1, DG2, EF.SOD).
    ///   - performActiveAuth: Whether to attempt Active Authentication if DG15 is available.
    ///   - trustAnchorsDER: DER-encoded CSCA certificates used to validate the Document Signer certificate.
    ///   - onProgress: Called with each localized progress message.
    /// - Returns: A ``PassportModel`` with all parsed data.
    /// - Throws: ``NFCError`` or `CancellationError`.
    public static func readPassport(
        transport: any NFCTagTransport,
        mrzKey: String,
        dataGroups: [DataGroupId] = [.com, .dg1, .dg2, .sod],
        performActiveAuth: Bool = true,
        trustAnchorsDER: [Data] = [],
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async throws -> PassportModel {
        try await PassportReader(transport: transport).readPassport(
            mrzKey: mrzKey,
            dataGroups: dataGroups,
            performActiveAuth: performActiveAuth,
            trustAnchorsDER: trustAnchorsDER,
            onProgress: onProgress
        )
    }
}
