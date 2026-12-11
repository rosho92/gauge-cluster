import Foundation
import IOKit

/// Minimal read-only client for the AppleSMC user client.
/// Gives fan speeds, temperatures and system power on Intel and Apple Silicon.
/// Key availability varies by model, so every read is optional.
final class SMC {
    private var connection: io_connect_t = 0
    /// Key metadata never changes at runtime, so cache it to halve IOKit calls.
    private var infoCache: [UInt32: (size: UInt32, type: String)] = [:]

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
    }

    deinit { IOServiceClose(connection) }

    func double(_ key: String) -> Double? {
        guard let (type, bytes) = read(key) else { return nil }
        switch type {
        case "flt ":
            guard bytes.count >= 4 else { return nil }
            let bits = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
            return Double(Float(bitPattern: bits))
        case "sp78":
            guard bytes.count >= 2 else { return nil }
            return Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))) / 256
        case "fpe2":
            guard bytes.count >= 2 else { return nil }
            return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1])) / 4
        case "ui8 ":
            return bytes.first.map { Double($0) }
        case "ui16":
            guard bytes.count >= 2 else { return nil }
            return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1]))
        case "ui32":
            guard bytes.count >= 4 else { return nil }
            return Double(bytes.prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) })
        default:
            return nil
        }
    }

    /// Every key the SMC exposes on this machine (typically 1–2k).
    func allKeys() -> [String] {
        guard let count = double("#KEY").map(Int.init) else { return [] }
        return (0..<count).compactMap { key(at: UInt32($0)) }
    }

    private func key(at index: UInt32) -> String? {
        var input = SMCParamStruct()
        input.data8 = Self.cmdGetKeyFromIndex
        input.data32 = index
        guard let out = call(&input), out.result == 0 else { return nil }
        return fourCCString(out.key)
    }

    // MARK: - Raw protocol

    private static let cmdGetKeyFromIndex: UInt8 = 8
    private static let kernelIndex: UInt32 = 2   // kSMCHandleYPCEvent
    private static let cmdReadKey: UInt8 = 5
    private static let cmdGetKeyInfo: UInt8 = 9

    private func read(_ key: String) -> (String, [UInt8])? {
        var input = SMCParamStruct()
        input.key = fourCC(key)
        let size: UInt32, type: String
        if let cached = infoCache[input.key] {
            (size, type) = cached
        } else {
            input.data8 = Self.cmdGetKeyInfo
            guard let info = call(&input), info.result == 0 else { return nil }
            size = info.keyInfo.dataSize
            type = fourCCString(info.keyInfo.dataType)
            infoCache[input.key] = (size, type)
        }

        input.keyInfo.dataSize = size
        input.data8 = Self.cmdReadKey
        guard let out = call(&input), out.result == 0 else { return nil }
        let bytes = withUnsafeBytes(of: out.bytes) { Array($0.prefix(Int(min(size, 32)))) }
        return (type, bytes)
    }

    private func call(_ input: inout SMCParamStruct) -> SMCParamStruct? {
        var output = SMCParamStruct()
        var outSize = MemoryLayout<SMCParamStruct>.stride
        let kr = IOConnectCallStructMethod(connection, Self.kernelIndex,
                                           &input, MemoryLayout<SMCParamStruct>.stride,
                                           &output, &outSize)
        return kr == KERN_SUCCESS ? output : nil
    }

    private func fourCC(_ s: String) -> UInt32 {
        s.utf8.prefix(4).reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
    }

    private func fourCCString(_ v: UInt32) -> String {
        String(bytes: [UInt8(v >> 24 & 0xff), UInt8(v >> 16 & 0xff), UInt8(v >> 8 & 0xff), UInt8(v & 0xff)],
               encoding: .ascii) ?? ""
    }
}

/// Mirrors the kernel's SMCParamStruct (80 bytes). Field order matters.
private struct SMCParamStruct {
    struct Version { var major: UInt8 = 0, minor: UInt8 = 0, build: UInt8 = 0, reserved: UInt8 = 0; var release: UInt16 = 0 }
    struct PLimitData { var version: UInt16 = 0, length: UInt16 = 0; var cpuPLimit: UInt32 = 0, gpuPLimit: UInt32 = 0, memPLimit: UInt32 = 0 }
    /// `pad` is C's trailing padding; without it Swift packs `result` into it and the struct shrinks to 76 bytes.
    struct KeyInfo { var dataSize: UInt32 = 0, dataType: UInt32 = 0; var dataAttributes: UInt8 = 0; var pad: (UInt8, UInt8, UInt8) = (0, 0, 0) }
    typealias Bytes32 = (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                         UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                         UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                         UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8)

    var key: UInt32 = 0
    var vers = Version()
    var pLimitData = PLimitData()
    var keyInfo = KeyInfo()
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: Bytes32 = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
                          0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
}
