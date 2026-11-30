import Foundation
import CryptoKit
import CommonCrypto
import LocalAuthentication
import Security

// Lock and encryption.
//
// - Every diary file is encrypted with one random 256-bit key (AES-GCM).
// - That key is stored twice:
//     1. in the diary folder, in "diary.key", wrapped with a key derived from the
//        passphrase (PBKDF2-SHA256). This is what opens the diary on a new Mac.
//     2. in this Mac's Keychain, so Touch ID / the Mac password can open it day to day.
// - While the app is locked the key is not in memory and nothing can be read or written.

enum VaultError: Error {
    case crypto
    case notEncrypted
    case badKeyFile
    case verify
}

enum Vault {
    static let magic = Data("MYDIARY1".utf8)    // format 1: not tied to a file name
    static let magic2 = Data("MYDIARY2".utf8)   // format 2: tied to the file's name
    static let rounds = 600_000
    static let checkText = Data("MYDIARY-CHECK".utf8)
    private static let service = "local.mydiary.key"

    /// The diary key, only while unlocked.
    static var key: SymmetricKey?

    struct KeyFile: Codable {
        var v: Int
        var id: String
        var salt: String
        var rounds: Int
        var wrapped: String
        var check: String
    }

    // MARK: Encrypting data

    static func isEncrypted(_ data: Data) -> Bool {
        guard data.count > magic.count else { return false }
        let head = data.prefix(magic.count)
        return head == magic || head == magic2
    }

    static func isFormat1(_ data: Data) -> Bool {
        data.count > magic.count && data.prefix(magic.count) == magic
    }

    private static func nameBytes(_ name: String) -> Data {
        Data(name.precomposedStringWithCanonicalMapping.utf8)
    }

    /// Encrypts `plain`. When `name` is given (the file's own name) the result only
    /// decrypts under that same name, so encrypted files cannot be swapped with each
    /// other by someone who can write to the folder or to Google Drive.
    static func seal(_ plain: Data, with k: SymmetricKey, name: String? = nil) throws -> Data {
        var out = Data()
        if let name = name {
            let box = try AES.GCM.seal(plain, using: k, authenticating: nameBytes(name))
            guard let combined = box.combined else { throw VaultError.crypto }
            out.append(magic2)
            out.append(combined)
        } else {
            let box = try AES.GCM.seal(plain, using: k)
            guard let combined = box.combined else { throw VaultError.crypto }
            out.append(magic)
            out.append(combined)
        }
        return out
    }

    static func open(_ data: Data, with k: SymmetricKey, name: String? = nil) throws -> Data {
        guard isEncrypted(data) else { throw VaultError.notEncrypted }
        let body = Data(data.dropFirst(magic.count))
        let box = try AES.GCM.SealedBox(combined: body)
        if isFormat1(data) {
            return try AES.GCM.open(box, using: k)
        }
        guard let name = name else { throw VaultError.crypto }
        return try AES.GCM.open(box, using: k, authenticating: nameBytes(name))
    }

    /// Returns readable data whether or not the file is encrypted; nil if it cannot be opened.
    static func readable(_ data: Data, name: String? = nil) -> Data? {
        if !isEncrypted(data) { return data }
        guard let k = key else { return nil }
        return try? open(data, with: k, name: name)
    }

    static func raw(_ k: SymmetricKey) -> Data {
        k.withUnsafeBytes { Data($0) }
    }

    // MARK: Passphrase

    static func derive(passphrase: String, salt: Data, rounds: Int) -> SymmetricKey? {
        var out = [UInt8](repeating: 0, count: 32)
        let saltBytes = [UInt8](salt)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            passphrase,
            passphrase.utf8.count,
            saltBytes,
            saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            UInt32(rounds),
            &out,
            out.count
        )
        if status != Int32(kCCSuccess) { return nil }
        return SymmetricKey(data: Data(out))
    }

    // MARK: Key file

    static func readKeyFile(_ url: URL) -> KeyFile? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(KeyFile.self, from: data)
    }

    static func unwrap(_ kf: KeyFile, passphrase: String) throws -> SymmetricKey {
        guard let salt = Data(base64Encoded: kf.salt),
              let wrapped = Data(base64Encoded: kf.wrapped),
              let kek = derive(passphrase: passphrase, salt: salt, rounds: kf.rounds) else {
            throw VaultError.badKeyFile
        }
        let rawKey = try open(wrapped, with: kek)   // fails when the passphrase is wrong
        guard rawKey.count == 32 else { throw VaultError.badKeyFile }
        let k = SymmetricKey(data: rawKey)
        guard verify(k, keyFile: kf) else { throw VaultError.verify }
        return k
    }

    static func verify(_ k: SymmetricKey, keyFile kf: KeyFile) -> Bool {
        guard let check = Data(base64Encoded: kf.check), let plain = try? open(check, with: k) else { return false }
        return plain == checkText
    }

    /// Writes the key file for `k`, protected by `passphrase`. The content is proven to
    /// open again with that passphrase before it is written to disk.
    static func writeKeyFile(at url: URL, key k: SymmetricKey, passphrase: String, id: String) throws {
        let salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        guard let kek = derive(passphrase: passphrase, salt: salt, rounds: rounds) else { throw VaultError.crypto }
        let kf = KeyFile(
            v: 1,
            id: id,
            salt: salt.base64EncodedString(),
            rounds: rounds,
            wrapped: try seal(raw(k), with: kek).base64EncodedString(),
            check: try seal(checkText, with: k).base64EncodedString()
        )
        let data = try JSONEncoder().encode(kf)
        let decoded = try JSONDecoder().decode(KeyFile.self, from: data)
        let again = try unwrap(decoded, passphrase: passphrase)
        guard raw(again) == raw(k) else { throw VaultError.verify }
        try data.write(to: url, options: .atomic)
    }

    // MARK: Keychain (this Mac)

    private static func query(_ id: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: id
        ]
    }

    @discardableResult
    static func storeInKeychain(_ k: SymmetricKey, id: String) -> Bool {
        SecItemDelete(query(id) as CFDictionary)
        var add = query(id)
        add[kSecValueData as String] = raw(k)
        add[kSecAttrLabel as String] = "My Diary key"
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    static func loadFromKeychain(id: String) -> SymmetricKey? {
        var q = query(id)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data, data.count == 32 else { return nil }
        return SymmetricKey(data: data)
    }

    // MARK: Touch ID / Mac password

    /// Asks for the fingerprint first. The Mac password is only asked when Touch ID is
    /// not available (for example the lid is closed) or when you choose it yourself.
    /// The fingerprint dialog that is currently on screen, if any.
    private static var activeContext: LAContext?

    /// Takes the fingerprint dialog off the screen (used when you switch to another app).
    static func cancelAuthentication() {
        activeContext?.invalidate()
        activeContext = nil
    }

    static func authenticate(reason: String, completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        activeContext = context
        context.localizedFallbackTitle = "Use Mac Password"
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { ok, err in
                if ok {
                    DispatchQueue.main.async { completion(true) }
                    return
                }
                let code = (err as NSError?)?.code ?? 0
                if code == LAError.userFallback.rawValue || code == LAError.biometryLockout.rawValue {
                    DispatchQueue.main.async { passwordOnly(reason: reason, completion: completion) }
                    return
                }
                DispatchQueue.main.async { completion(false) }
            }
            return
        }
        passwordOnly(reason: reason, completion: completion)
    }

    private static func passwordOnly(reason: String, completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        activeContext = context
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            completion(false)
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            DispatchQueue.main.async { completion(ok) }
        }
    }

    // MARK: Self-test

    /// Runs the whole path (create key file, encrypt, read back, unlock with passphrase,
    /// decrypt, reject a wrong passphrase and a wrong key) in a temporary folder.
    /// Encryption is only switched on when this passes on this Mac.
    static func selfTest() -> Bool {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("MyDiary-selftest-" + UUID().uuidString)
        defer { try? fm.removeItem(at: dir) }
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let keyURL = dir.appendingPathComponent("diary.key")
            let pass = "test-" + UUID().uuidString
            let k = SymmetricKey(size: .bits256)
            try writeKeyFile(at: keyURL, key: k, passphrase: pass, id: "selftest")

            let sample = Data("Sample entry: ünïcödé ✓ 日本語\nsecond line".utf8)
            let fileURL = dir.appendingPathComponent("a.md")
            try seal(sample, with: k).write(to: fileURL, options: .atomic)
            let stored = try Data(contentsOf: fileURL)
            if !isEncrypted(stored) || stored == sample { return false }

            guard let kf = readKeyFile(keyURL) else { return false }
            let k2 = try unwrap(kf, passphrase: pass)
            if try open(stored, with: k2) != sample { return false }
            if (try? unwrap(kf, passphrase: pass + "x")) != nil { return false }
            if (try? open(stored, with: SymmetricKey(size: .bits256))) != nil { return false }

            // Name-bound format: opens under its own name only.
            let bound = try seal(sample, with: k, name: "a.md")
            if try open(bound, with: k2, name: "a.md") != sample { return false }
            if (try? open(bound, with: k2, name: "b.md")) != nil { return false }
            if (try? open(bound, with: k2)) != nil { return false }
            return true
        } catch {
            return false
        }
    }
}
