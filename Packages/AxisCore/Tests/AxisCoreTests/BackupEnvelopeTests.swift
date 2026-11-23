import Foundation
import XCTest
@testable import AxisCore

private struct TestPortableAEAD: AESGCMProvider, Sendable {
    enum AEADError: Error {
        case malformed
        case authFailed
    }

    private func keystream(key: Data, nonce: Data, count: Int) -> Data {
        var out = Data(capacity: count)
        var counter: UInt32 = 0
        while out.count < count {
            var blockInput = key
            blockInput.append(nonce)
            var cBE = counter.bigEndian
            withUnsafeBytes(of: &cBE) { blockInput.append(contentsOf: $0) }
            let block = PureCrypto.sha256(blockInput)
            out.append(block)
            counter &+= 1
        }
        return Data(out.prefix(count))
    }

    func seal(_ data: Data, key: Data) throws -> Data {
        var rng = SystemRandomNumberGenerator()
        var nonce = Data(count: 12)
        for i in 0..<12 { nonce[i] = UInt8.random(in: 0...255, using: &rng) }

        let ks = keystream(key: key, nonce: nonce, count: data.count)
        var ciphertext = Data(count: data.count)
        for i in 0..<data.count {
            ciphertext[i] = data[i] ^ ks[i]
        }
        var authInput = nonce
        authInput.append(ciphertext)
        let tag = PureCrypto.hmacSHA256(key: key, message: authInput).prefix(16)
        return nonce + ciphertext + tag
    }

    func open(_ combined: Data, key: Data) throws -> Data {
        guard combined.count >= 28 else { throw AEADError.malformed }
        let nonce = Data(combined.prefix(12))
        let tag = Data(combined.suffix(16))
        let ciphertext = Data(combined.dropFirst(12).dropLast(16))

        var authInput = nonce
        authInput.append(ciphertext)
        let expectedTag = Data(PureCrypto.hmacSHA256(key: key, message: authInput).prefix(16))
        guard tag == expectedTag else { throw AEADError.authFailed }

        let ks = keystream(key: key, nonce: nonce, count: ciphertext.count)
        var plaintext = Data(count: ciphertext.count)
        for i in 0..<ciphertext.count {
            plaintext[i] = ciphertext[i] ^ ks[i]
        }
        return plaintext
    }
}

final class BackupEnvelopeTests: XCTestCase {
    private func makeTempDBPath(suffix: String = "bk") -> String {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_bk_test_\(suffix)_\(UUID().uuidString).sqlite")
            .path
    }

    func testSealAndOpenRoundTripWithDistinctNonces() throws {
        let provider = TestPortableAEAD()
        let payload = Data("SQLite format 3\0payload-test".utf8)
        let env1 = try BackupEnvelope.seal(sqliteData: payload, passphrase: "axis-strong-pass", provider: provider)
        let env2 = try BackupEnvelope.seal(sqliteData: payload, passphrase: "axis-strong-pass", provider: provider)

        XCTAssertNotEqual(env1, env2)
        XCTAssertEqual(try BackupEnvelope.open(envelopeData: env1, passphrase: "axis-strong-pass", provider: provider), payload)
        XCTAssertEqual(try BackupEnvelope.open(envelopeData: env2, passphrase: "axis-strong-pass", provider: provider), payload)
    }

    func testWrongPassphraseTamperedBytesAndTruncatedPayloadFail() throws {
        let provider = TestPortableAEAD()
        var sealed = try BackupEnvelope.seal(sqliteData: Data("secret-data".utf8), passphrase: "right-password", provider: provider)

        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: sealed, passphrase: "wrong-password", provider: provider))
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: sealed, passphrase: "", provider: provider))
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: Data(sealed.prefix(20)), passphrase: "right-password", provider: provider))
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: Data("BADMAGIC".utf8), passphrase: "right-password", provider: provider))

        sealed[sealed.count - 1] ^= 0xFF
        XCTAssertThrowsError(try BackupEnvelope.open(envelopeData: sealed, passphrase: "right-password", provider: provider))
    }

    func testUserDatabaseExportAndRestoreRoundTripPreservesAllRecords() throws {
        let provider = TestPortableAEAD()
        let src = try UserDatabase(path: makeTempDBPath(suffix: "src"))
        try src.logMealSnapshot(MealLogSnapshot(
            id: "m1",
            logicalDate: "2026-11-22",
            foodName: "Pechuga cruda",
            kcal100g: 106,
            protein100g: 22.5,
            carbs100g: 0,
            fat100g: 1.9,
            weightGrams: 180,
            state: .raw,
            trustBadge: .usdaCurated
        ))
        try src.logWorkoutSet(WorkoutSetLog(
            id: "w1",
            sessionId: "s1",
            logicalDate: "2026-11-22",
            exerciseId: "split_squat",
            exerciseName: "Split Squat",
            side: .left,
            weightKg: 12.0,
            reps: 8,
            rir: 2,
            isWorkingSet: true
        ))
        try src.appendRunGPSBatch(
            sessionId: "run-1",
            points: [RunGPSPoint(timestampMs: 1_700_000_000_000, lat: -34.60, lon: -58.38, horizontalAccuracyM: 4.0, speedMps: 3.1, altitudeM: 21.0)]
        )

        let encrypted = try src.exportEncryptedBackup(passphrase: "backup-pass-2026", provider: provider)

        let dst = try UserDatabase(path: makeTempDBPath(suffix: "dst"))
        try dst.restoreEncryptedBackup(data: encrypted, passphrase: "backup-pass-2026", provider: provider)

        let meals = try dst.fetchMealLogs(logicalDate: "2026-11-22")
        XCTAssertEqual(meals.count, 1)
        XCTAssertEqual(meals.first?.foodName, "Pechuga cruda")

        let sets = try dst.fetchWorkoutSets(logicalDate: "2026-11-22")
        XCTAssertEqual(sets.count, 1)
        XCTAssertEqual(sets.first?.side, .left)

        let run = try dst.recoverActiveRunSession()
        XCTAssertEqual(run?.sessionId, "run-1")
        XCTAssertEqual(run?.points.count, 1)
    }

    func testRestoreRejectsNonSQLitePayloadEvenInsideValidEnvelope() throws {
        let provider = TestPortableAEAD()
        let fakeEnvelope = try BackupEnvelope.seal(sqliteData: Data("NOT_SQLITE_BYTES".utf8), passphrase: "pw", provider: provider)
        let dst = try UserDatabase(path: makeTempDBPath(suffix: "reject"))
        XCTAssertThrowsError(try dst.restoreEncryptedBackup(data: fakeEnvelope, passphrase: "pw", provider: provider))
    }

    func testPureCryptoMatchesRFC6234AndRFC4231AndRFC8018Vectors() {
        func hex(_ data: Data) -> String {
            data.map { String(format: "%02x", $0) }.joined()
        }

        // RFC 6234 / FIPS 180-4 SHA-256
        XCTAssertEqual(
            hex(PureCrypto.sha256(Data("abc".utf8))),
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        )
        XCTAssertEqual(
            hex(PureCrypto.sha256(Data("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq".utf8))),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        )

        // RFC 4231 HMAC-SHA-256 Test Case 2
        XCTAssertEqual(
            hex(PureCrypto.hmacSHA256(
                key: Data("Jefe".utf8),
                message: Data("what do ya want for nothing?".utf8)
            )),
            "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
        )

        // RFC 8018 / RFC 7914 PBKDF2-HMAC-SHA256
        XCTAssertEqual(
            hex(PureCrypto.pbkdf2HMACSHA256(
                passphrase: Data("password".utf8),
                salt: Data("salt".utf8),
                iterations: 1,
                keyByteCount: 32
            )),
            "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"
        )
        XCTAssertEqual(
            hex(PureCrypto.pbkdf2HMACSHA256(
                passphrase: Data("password".utf8),
                salt: Data("salt".utf8),
                iterations: 2,
                keyByteCount: 32
            )),
            "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43"
        )
        XCTAssertEqual(
            hex(PureCrypto.pbkdf2HMACSHA256(
                passphrase: Data("password".utf8),
                salt: Data("salt".utf8),
                iterations: 4096,
                keyByteCount: 32
            )),
            "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a"
        )
    }

    func testSealRejectsIterationsBelowMinOrAboveMaxIterations() {
        let provider = TestPortableAEAD()
        let payload = Data("SQLite format 3\0payload-test".utf8)

        XCTAssertThrowsError(
            try BackupEnvelope.seal(
                sqliteData: payload,
                passphrase: "axis-strong-pass",
                provider: provider,
                iterations: BackupEnvelope.minIterations - 1
            )
        ) { err in
            XCTAssertEqual(err as? BackupEnvelopeError, .invalidIterations(BackupEnvelope.minIterations - 1))
        }

        XCTAssertThrowsError(
            try BackupEnvelope.seal(
                sqliteData: payload,
                passphrase: "axis-strong-pass",
                provider: provider,
                iterations: BackupEnvelope.maxIterations + 1
            )
        ) { err in
            XCTAssertEqual(err as? BackupEnvelopeError, .invalidIterations(BackupEnvelope.maxIterations + 1))
        }
    }
}
