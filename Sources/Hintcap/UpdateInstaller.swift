import Foundation
import HintcapCore
import Security

/// Downloads a release, proves that it is ours, and puts it in place of the running app.
///
/// The proof is the code signature: the new app must meet the running app's own designated requirement,
/// which names its bundle identifier and certificate. It must also really be the version that was offered,
/// so an old release can't be passed off as a new one.
nonisolated enum UpdateInstaller {
    enum Failure: Error { case download, unpack, untrusted }

    static var hasStableSignature: Bool {
        guard let requirement = try? ownRequirement() else { return false }
        var text: CFString?
        guard SecRequirementCopyString(requirement, [], &text) == errSecSuccess, let text = text as String? else { return false }
        return text.contains("certificate")
    }

    /// Read from disk, because `Bundle` caches what it has read.
    static func version(of app: URL) -> Version? {
        let plist = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist"))
        return (plist?["CFBundleShortVersionString"] as? String).flatMap(Version.init)
    }

    @concurrent static func install(_ release: Release, over app: URL) async throws {
        // On the same volume as the app, so that replacing it is a single step.
        let workspace = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? FileManager.default.removeItem(at: workspace) }

        let (download, response) = try await URLSession.shared.download(from: release.archive)
        defer { try? FileManager.default.removeItem(at: download) }
        if let http = response as? HTTPURLResponse, http.statusCode != 200 { throw Failure.download }

        try unpack(download, into: workspace)
        let update = workspace.appending(path: "Hintcap.app")
        try verify(update, is: release.version, replacing: app)
        _ = try FileManager.default.replaceItemAt(app, withItemAt: update)
    }

    static func verify(_ update: URL, is version: Version, replacing app: URL) throws {
        guard isSigned(update, meeting: try ownRequirement()),
              Self.version(of: update) == version,
              let current = Self.version(of: app), version > current
        else { throw Failure.untrusted }
    }

    private static func unpack(_ archive: URL, into folder: URL) throws {
        let ditto = Process()
        ditto.executableURL = URL(filePath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", archive.path, folder.path]
        ditto.standardError = FileHandle.nullDevice
        try ditto.run()
        ditto.waitUntilExit()
        guard ditto.terminationStatus == 0 else { throw Failure.unpack }
    }

    private static func isSigned(_ app: URL, meeting requirement: SecRequirement) -> Bool {
        // A link could lead to a different app than the one that gets installed.
        guard (try? app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false else { return false }
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSRestrictSymlinks)
        return SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
    }

    private static func ownRequirement() throws -> SecRequirement {
        var code: SecCode?
        var staticCode: SecStaticCode?
        var requirement: SecRequirement?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopyDesignatedRequirement(staticCode, [], &requirement) == errSecSuccess, let requirement
        else { throw Failure.untrusted }
        return requirement
    }
}
