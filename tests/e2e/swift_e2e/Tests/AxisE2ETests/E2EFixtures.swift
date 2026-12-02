import Foundation
import XCTest
@testable import AxisCore

/// Pure-Swift test AEAD provider conforming to `AESGCMProvider` so `UserDatabase` and `BackupEnvelope`
/// backup/restore round-trips execute deterministically on Linux without Apple CryptoKit.
struct TestAESGCMProvider: AESGCMProvider, Sendable {
    enum ProviderError: Error {
        case invalidPayload
        case authenticationFailed
    }

    private func deriveStream(_ key: Data, nonce: Data, length: Int) -> Data {
        var out = Data(capacity: length)
        var counter: UInt32 = 0
        while out.count < length {
            var state = UInt64(0xcbf29ce484222325)
            for b in key { state = (state ^ UInt64(b)) &* 0x100000001b3 }
            for b in nonce { state = (state ^ UInt64(b)) &* 0x100000001b3 }
            for shift in stride(from: 0, to: 32, by: 8) {
                state = (state ^ UInt64((counter >> shift) & 0xff)) &* 0x100000001b3
            }
            for shift in stride(from: 0, to: 64, by: 8) {
                if out.count < length {
                    out.append(UInt8((state >> shift) & 0xff))
                }
            }
            counter &+= 1
        }
        return out
    }

    private func computeTag(key: Data, nonce: Data, ciphertext: Data) -> Data {
        var acc1: UInt64 = 0x9e3779b97f4a7c15
        var acc2: UInt64 = 0xbf58476d1ce4e5b9
        for b in key { acc1 = (acc1 ^ UInt64(b)) &* 0x100000001b3 }
        for b in nonce { acc2 = (acc2 ^ UInt64(b)) &* 0x94d049bb133111eb }
        for (idx, b) in ciphertext.enumerated() {
            acc1 = (acc1 &+ UInt64(b) &+ UInt64(idx)) &* 0x100000001b3
            acc2 ^= acc1.rotateLeft(by: 13)
        }
        var tag = Data(capacity: 16)
        withUnsafeBytes(of: acc1.littleEndian) { tag.append(contentsOf: $0) }
        withUnsafeBytes(of: acc2.littleEndian) { tag.append(contentsOf: $0) }
        return tag
    }

    func seal(_ data: Data, key: Data) throws -> Data {
        var nonce = Data(count: 12)
        for i in 0..<12 {
            nonce[i] = UInt8.random(in: 0...255)
        }
        let stream = deriveStream(key, nonce: nonce, length: data.count)
        var ciphertext = Data(count: data.count)
        for i in 0..<data.count {
            ciphertext[i] = data[i] ^ stream[i]
        }
        let tag = computeTag(key: key, nonce: nonce, ciphertext: ciphertext)
        return nonce + ciphertext + tag
    }

    func open(_ combined: Data, key: Data) throws -> Data {
        guard combined.count >= 28 else { throw ProviderError.invalidPayload }
        let nonce = combined.prefix(12)
        let tag = combined.suffix(16)
        let ciphertext = combined.dropFirst(12).dropLast(16)
        let expectedTag = computeTag(key: key, nonce: Data(nonce), ciphertext: Data(ciphertext))
        guard tag == expectedTag else { throw ProviderError.authenticationFailed }
        let stream = deriveStream(key, nonce: Data(nonce), length: ciphertext.count)
        var plaintext = Data(count: ciphertext.count)
        for i in 0..<ciphertext.count {
            plaintext[i] = ciphertext[ciphertext.startIndex + i] ^ stream[i]
        }
        return plaintext
    }
}

private extension UInt64 {
    func rotateLeft(by bits: UInt64) -> UInt64 {
        (self << bits) | (self >> (64 - bits))
    }
}

enum E2EFixtures {
    static var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // AxisE2ETests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // swift_e2e
            .deletingLastPathComponent() // e2e
            .deletingLastPathComponent() // tests
            .deletingLastPathComponent() // repoRoot
    }

    static var foodsDBPath: String {
        repoRoot.appendingPathComponent("GuzzFit/Resources/axis_foods.db").path
    }

    static func makeTempDBPath(name: String = UUID().uuidString) -> String {
        let path = FileManager.default.temporaryDirectory
            .appendingPathComponent("axis_e2e_\(name)_\(UUID().uuidString).sqlite")
            .path
        try? FileManager.default.removeItem(atPath: path)
        try? FileManager.default.removeItem(atPath: path + "-wal")
        try? FileManager.default.removeItem(atPath: path + "-shm")
        try? FileManager.default.removeItem(atPath: path + ".bak")
        return path
    }

    static func makeBUEDate(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        var comps = DateComponents()
        comps.timeZone = TimeZone(identifier: "America/Argentina/Buenos_Aires")
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return Calendar(identifier: .gregorian).date(from: comps)!
    }

    static var defaultClearance: SpineClearance {
        SpineClearance(plyometricsCleared: false, sprintsCleared: false, medicalFollowUpCleared: false)
    }

    static var clearedPhase4: SpineClearance {
        SpineClearance(plyometricsCleared: true, sprintsCleared: true, medicalFollowUpCleared: true)
    }

    static var greenRedFlags: RedFlagChecklist {
        RedFlagChecklist(
            radiatingLegPain: false,
            paresthesia: false,
            motorWeakness: false,
            nocturnalPain: false,
            morningStiffnessOver30Min: false
        )
    }

    static var homeEquipment: EquipmentProfile {
        EquipmentProfile.casaDefault
    }
}
