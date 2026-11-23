import Foundation

public enum BackupEnvelopeError: Error, Sendable, Equatable {
    case emptyPassphrase
    case invalidHeader
    case unsupportedVersion(UInt8)
    case invalidIterations(UInt32)
    case corruptedPayload
    case checksumMismatch
}

/// Portable encrypted `.axisbackup` envelope format:
/// `[8B magic "AXISBK1\0"] [1B version=1] [4B PBKDF2 iterations BE] [16B salt] [AEAD(32B SHA256 || sqliteBytes)]`
///
/// Uses pure-Swift RFC 6234 SHA-256, RFC 2104 HMAC-SHA256, and RFC 8018 PBKDF2-HMAC-SHA256,
/// delegating authenticated encryption (AES-256-GCM) to the injected `AESGCMProvider`.
public enum BackupEnvelope {
    private static let magic = Data("AXISBK1\0".utf8) // 8 bytes
    private static let currentVersion: UInt8 = 1
    public static let defaultIterations: UInt32 = 25_000
    public static let minIterations: UInt32 = 1_000
    public static let maxIterations: UInt32 = 5_000_000
    private static let saltLength = 16
    private static let headerLength = 8 + 1 + 4 + 16 // 29 bytes

    public static func seal(
        sqliteData: Data,
        passphrase: String,
        provider: AESGCMProvider,
        iterations: UInt32 = defaultIterations
    ) throws -> Data {
        guard !passphrase.isEmpty else {
            throw BackupEnvelopeError.emptyPassphrase
        }
        guard iterations >= Self.minIterations, iterations <= Self.maxIterations else {
            throw BackupEnvelopeError.invalidIterations(iterations)
        }

        var rng = SystemRandomNumberGenerator()
        var salt = Data(count: saltLength)
        for i in 0..<saltLength {
            salt[i] = UInt8.random(in: 0...255, using: &rng)
        }

        let key = PureCrypto.pbkdf2HMACSHA256(
            passphrase: Data(passphrase.utf8),
            salt: salt,
            iterations: Int(iterations),
            keyByteCount: 32
        )

        let digest = PureCrypto.sha256(sqliteData)
        var innerPayload = Data(capacity: digest.count + sqliteData.count)
        innerPayload.append(digest)
        innerPayload.append(sqliteData)

        let sealedPayload = try provider.seal(innerPayload, key: key)

        var envelope = Data(capacity: headerLength + sealedPayload.count)
        envelope.append(magic)
        envelope.append(currentVersion)
        var iterBE = iterations.bigEndian
        withUnsafeBytes(of: &iterBE) { envelope.append(contentsOf: $0) }
        envelope.append(salt)
        envelope.append(sealedPayload)
        return envelope
    }

    public static func open(
        envelopeData: Data,
        passphrase: String,
        provider: AESGCMProvider
    ) throws -> Data {
        guard !passphrase.isEmpty else {
            throw BackupEnvelopeError.emptyPassphrase
        }
        guard envelopeData.count > headerLength else {
            throw BackupEnvelopeError.invalidHeader
        }
        guard envelopeData.prefix(8) == magic else {
            throw BackupEnvelopeError.invalidHeader
        }

        let version = envelopeData[envelopeData.startIndex + 8]
        guard version == currentVersion else {
            throw BackupEnvelopeError.unsupportedVersion(version)
        }

        let iterStart = envelopeData.startIndex + 9
        let iterBytes = envelopeData[iterStart..<(iterStart + 4)]
        let iterations = iterBytes.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard iterations >= Self.minIterations, iterations <= Self.maxIterations else {
            throw BackupEnvelopeError.invalidIterations(iterations)
        }

        let saltStart = iterStart + 4
        let salt = Data(envelopeData[saltStart..<(saltStart + saltLength)])
        let sealedPayload = Data(envelopeData[(saltStart + saltLength)...])

        let key = PureCrypto.pbkdf2HMACSHA256(
            passphrase: Data(passphrase.utf8),
            salt: salt,
            iterations: Int(iterations),
            keyByteCount: 32
        )

        let innerPayload = try provider.open(sealedPayload, key: key)
        guard innerPayload.count >= 32 else {
            throw BackupEnvelopeError.corruptedPayload
        }

        let expectedChecksum = Data(innerPayload.prefix(32))
        let sqliteData = Data(innerPayload.dropFirst(32))
        let actualChecksum = PureCrypto.sha256(sqliteData)
        guard constantTimeEquals(expectedChecksum, actualChecksum) else {
            throw BackupEnvelopeError.checksumMismatch
        }
        return sqliteData
    }

    private static func constantTimeEquals(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) {
            diff |= (x ^ y)
        }
        return diff == 0
    }
}

// MARK: - Pure-Swift SHA-256 / HMAC-SHA256 / PBKDF2-HMAC-SHA256

enum PureCrypto {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ]

    private static let initialH: (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32) = (
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
    )

    private static func compressBlock(
        state: inout (UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32, UInt32),
        w: inout [UInt32]
    ) {
        for i in 16..<64 {
            let s0 = ror(w[i - 15], 7) ^ ror(w[i - 15], 18) ^ (w[i - 15] >> 3)
            let s1 = ror(w[i - 2], 17) ^ ror(w[i - 2], 19) ^ (w[i - 2] >> 10)
            w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
        }
        var a = state.0, b = state.1, c = state.2, d = state.3
        var e = state.4, f = state.5, g = state.6, h = state.7
        for i in 0..<64 {
            let s1 = ror(e, 6) ^ ror(e, 11) ^ ror(e, 25)
            let ch = (e & f) ^ ((~e) & g)
            let temp1 = h &+ s1 &+ ch &+ k[i] &+ w[i]
            let s0 = ror(a, 2) ^ ror(a, 13) ^ ror(a, 22)
            let maj = (a & b) ^ (a & c) ^ (b & c)
            let temp2 = s0 &+ maj

            h = g; g = f; f = e; e = d &+ temp1
            d = c; c = b; b = a; a = temp1 &+ temp2
        }
        state.0 = state.0 &+ a; state.1 = state.1 &+ b; state.2 = state.2 &+ c; state.3 = state.3 &+ d
        state.4 = state.4 &+ e; state.5 = state.5 &+ f; state.6 = state.6 &+ g; state.7 = state.7 &+ h
    }

    static func sha256(_ message: Data) -> Data {
        var bytes = [UInt8](message)
        let bitLen = UInt64(bytes.count) &* 8
        bytes.append(0x80)
        while bytes.count % 64 != 56 {
            bytes.append(0x00)
        }
        var bitLenBE = bitLen.bigEndian
        withUnsafeBytes(of: &bitLenBE) { bytes.append(contentsOf: $0) }

        var state = initialH
        var w = [UInt32](repeating: 0, count: 64)
        for chunkStart in stride(from: 0, to: bytes.count, by: 64) {
            for i in 0..<16 {
                let idx = chunkStart + i * 4
                w[i] = (UInt32(bytes[idx]) << 24)
                    | (UInt32(bytes[idx + 1]) << 16)
                    | (UInt32(bytes[idx + 2]) << 8)
                    | UInt32(bytes[idx + 3])
            }
            compressBlock(state: &state, w: &w)
        }

        let words = [state.0, state.1, state.2, state.3, state.4, state.5, state.6, state.7]
        var out = Data(capacity: 32)
        for word in words {
            var be = word.bigEndian
            withUnsafeBytes(of: &be) { out.append(contentsOf: $0) }
        }
        return out
    }

    static func hmacSHA256(key: Data, message: Data) -> Data {
        var kBytes = [UInt8](key)
        if kBytes.count > 64 {
            kBytes = [UInt8](sha256(key))
        }
        if kBytes.count < 64 {
            kBytes.append(contentsOf: [UInt8](repeating: 0, count: 64 - kBytes.count))
        }
        let iPad = kBytes.map { $0 ^ 0x36 }
        let oPad = kBytes.map { $0 ^ 0x5c }

        var inner = Data(iPad)
        inner.append(message)
        let innerHash = sha256(inner)

        var outer = Data(oPad)
        outer.append(innerHash)
        return sha256(outer)
    }

    static func pbkdf2HMACSHA256(
        passphrase: Data,
        salt: Data,
        iterations: Int,
        keyByteCount: Int
    ) -> Data {
        var kBytes = [UInt8](passphrase)
        if kBytes.count > 64 {
            kBytes = [UInt8](sha256(passphrase))
        }
        if kBytes.count < 64 {
            kBytes.append(contentsOf: [UInt8](repeating: 0, count: 64 - kBytes.count))
        }

        var w = [UInt32](repeating: 0, count: 64)
        var iState = initialH
        for i in 0..<16 {
            let idx = i * 4
            w[i] = (UInt32(kBytes[idx] ^ 0x36) << 24)
                | (UInt32(kBytes[idx + 1] ^ 0x36) << 16)
                | (UInt32(kBytes[idx + 2] ^ 0x36) << 8)
                | UInt32(kBytes[idx + 3] ^ 0x36)
        }
        compressBlock(state: &iState, w: &w)

        var oState = initialH
        for i in 0..<16 {
            let idx = i * 4
            w[i] = (UInt32(kBytes[idx] ^ 0x5c) << 24)
                | (UInt32(kBytes[idx + 1] ^ 0x5c) << 16)
                | (UInt32(kBytes[idx + 2] ^ 0x5c) << 8)
                | UInt32(kBytes[idx + 3] ^ 0x5c)
        }
        compressBlock(state: &oState, w: &w)

        // Precompute inner/outer 32-byte message hash helper reusing iState/oState
        @inline(__always)
        func hmac32(_ msg: inout [UInt32]) {
            // Inner hash of 32-byte message (8 UInt32 words) following 64-byte iPad block -> total 96 bytes (768 bits)
            var st = iState
            w[0] = msg[0]; w[1] = msg[1]; w[2] = msg[2]; w[3] = msg[3]
            w[4] = msg[4]; w[5] = msg[5]; w[6] = msg[6]; w[7] = msg[7]
            w[8] = 0x8000_0000
            for idx in 9..<15 { w[idx] = 0 }
            w[15] = 768 // (64 + 32) * 8
            compressBlock(state: &st, w: &w)

            // Outer hash of 32-byte inner digest following 64-byte oPad block -> total 96 bytes (768 bits)
            var outSt = oState
            w[0] = st.0; w[1] = st.1; w[2] = st.2; w[3] = st.3
            w[4] = st.4; w[5] = st.5; w[6] = st.6; w[7] = st.7
            w[8] = 0x8000_0000
            for idx in 9..<15 { w[idx] = 0 }
            w[15] = 768
            compressBlock(state: &outSt, w: &w)

            msg[0] = outSt.0; msg[1] = outSt.1; msg[2] = outSt.2; msg[3] = outSt.3
            msg[4] = outSt.4; msg[5] = outSt.5; msg[6] = outSt.6; msg[7] = outSt.7
        }

        let blockCount = (keyByteCount + 31) / 32
        var derived = Data(capacity: blockCount * 32)
        var uWords = [UInt32](repeating: 0, count: 8)
        var tWords = [UInt32](repeating: 0, count: 8)

        for blockIndex in 1...blockCount {
            var saltBlock = salt
            var idxBE = UInt32(blockIndex).bigEndian
            withUnsafeBytes(of: &idxBE) { saltBlock.append(contentsOf: $0) }
            let u1Data = hmacSHA256(key: passphrase, message: saltBlock)
            for i in 0..<8 {
                let idx = i * 4
                let word = (UInt32(u1Data[idx]) << 24)
                    | (UInt32(u1Data[idx + 1]) << 16)
                    | (UInt32(u1Data[idx + 2]) << 8)
                    | UInt32(u1Data[idx + 3])
                uWords[i] = word
                tWords[i] = word
            }
            if iterations > 1 {
                for _ in 2...iterations {
                    hmac32(&uWords)
                    for j in 0..<8 {
                        tWords[j] ^= uWords[j]
                    }
                }
            }
            for word in tWords {
                var be = word.bigEndian
                withUnsafeBytes(of: &be) { derived.append(contentsOf: $0) }
            }
        }
        return Data(derived.prefix(keyByteCount))
    }

    private static func ror(_ value: UInt32, _ shift: UInt32) -> UInt32 {
        (value >> shift) | (value << (32 - shift))
    }
}
