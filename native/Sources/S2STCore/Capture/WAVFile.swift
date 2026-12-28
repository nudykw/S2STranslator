import Foundation

/// Minimal 16-bit PCM mono WAV writer/reader for smoke tests.
public enum WAVFile {
    public static let sampleRate: UInt32 = 16_000

    public static func write(samples: [Float], to url: URL) throws {
        var data = Data()
        let dataBytes = UInt32(samples.count * MemoryLayout<Int16>.size)
        let byteRate = sampleRate * 2
        data.append(contentsOf: Array("RIFF".utf8))
        data.appendLE(UInt32(36 + dataBytes))
        data.append(contentsOf: Array("WAVEfmt ".utf8))
        data.appendLE(UInt32(16))          // fmt chunk size
        data.appendLE(UInt16(1))           // PCM
        data.appendLE(UInt16(1))           // mono
        data.appendLE(sampleRate)
        data.appendLE(byteRate)
        data.appendLE(UInt16(2))           // block align
        data.appendLE(UInt16(16))          // bits per sample
        data.append(contentsOf: Array("data".utf8))
        data.appendLE(dataBytes)
        for sample in samples {
            let clamped = max(-1, min(1, sample))
            let value = Int16(clamped * Float(Int16.max))
            data.appendLE(UInt16(bitPattern: value))
        }
        try data.write(to: url)
    }

    public static func read(from url: URL) throws -> [Float] {
        let data = try Data(contentsOf: url)
        guard data.count >= 44, data.prefix(4) == Data("RIFF".utf8) else {
            throw ConfigError.invalid("not a WAV file: \(url.path)")
        }
        // Find the "data" chunk (skip arbitrary metadata chunks).
        var offset = 12
        while offset + 8 <= data.count {
            let id = data[offset..<(offset + 4)]
            let size = Int(data[offset + 4..<(offset + 8)].withUnsafeBytes {
                UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))
            })
            let payloadStart = offset + 8
            if id == Data("data".utf8) {
                let end = min(data.count, payloadStart + size)
                var result: [Float] = []
                result.reserveCapacity((end - payloadStart) / 2)
                var index = payloadStart
                while index + 2 <= end {
                    let raw = data[index..<(index + 2)].withUnsafeBytes {
                        Int16(littleEndian: $0.loadUnaligned(as: Int16.self))
                    }
                    result.append(Float(raw) / Float(Int16.max))
                    index += 2
                }
                return result
            }
            offset = payloadStart + size + (size % 2)
        }
        throw ConfigError.invalid("no data chunk in WAV: \(url.path)")
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var little = value.littleEndian
        Swift.withUnsafeBytes(of: &little) { append(contentsOf: $0) }
    }
}
