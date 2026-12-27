import Foundation
import Testing
@testable import S2STCore

struct WAVFileTests {
    @Test("WAV round-trip keeps mono 16 kHz samples")
    func roundTrip() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("s2st-wav-test-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        let samples: [Float] = (0..<1600).map { sin(Float($0) * 0.05) * 0.5 }
        try WAVFile.write(samples: samples, to: url)
        let read = try WAVFile.read(from: url)
        #expect(read.count == samples.count)
        for (a, b) in zip(samples, read) {
            #expect(abs(a - b) < 0.001)
        }
    }
}
