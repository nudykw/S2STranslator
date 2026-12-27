import CoreAudio
import Foundation

/// Core Audio output device lookup (used by the smoke-test player and,
/// later, by the P02_02 BlackHole guide check: "check again").
public enum CoreAudioDevices {
    public struct OutputDevice: Sendable, Hashable {
        public let id: AudioObjectID
        public let name: String
        public let channels: Int
    }

    private static func address(
        _ selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    public static func outputDevices() -> [OutputDevice] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var listAddress = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &listAddress, 0, nil, &size) == noErr,
              size > 0 else { return [] }
        var ids = [AudioObjectID](
            repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size
        )
        guard AudioObjectGetPropertyData(system, &listAddress, 0, nil, &size, &ids) == noErr else {
            return []
        }

        var result: [OutputDevice] = []
        for id in ids {
            var nameAddress = address(kAudioObjectPropertyName)
            var nameValue: Unmanaged<CFString>?
            var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            let nameStatus = AudioObjectGetPropertyData(
                id, &nameAddress, 0, nil, &nameSize, &nameValue
            )
            let name = (nameStatus == noErr ? nameValue?.takeRetainedValue() as String? : nil) ?? ""

            var streamAddress = address(
                kAudioDevicePropertyStreamConfiguration,
                scope: kAudioDevicePropertyScopeOutput
            )
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streamAddress, 0, nil, &streamSize) == noErr,
                  streamSize > 0 else { continue }
            let buffer = UnsafeMutableRawPointer.allocate(
                byteCount: Int(streamSize), alignment: MemoryLayout<AudioBufferList>.alignment
            )
            defer { buffer.deallocate() }
            guard AudioObjectGetPropertyData(id, &streamAddress, 0, nil, &streamSize, buffer) == noErr else {
                continue
            }
            let abl = UnsafeMutableAudioBufferListPointer(
                buffer.assumingMemoryBound(to: AudioBufferList.self)
            )
            let channels = abl.reduce(0) { $0 + Int($1.mNumberChannels) }
            if channels > 0 {
                result.append(OutputDevice(id: id, name: name, channels: channels))
            }
        }
        return result.sorted { $0.name < $1.name }
    }

    /// Case-insensitive substring match (same rule as the MVP resolver).
    public static func findOutput(named name: String) -> OutputDevice? {
        let needle = name.lowercased()
        return outputDevices().first { $0.name.lowercased().contains(needle) }
    }

    public static func defaultOutput() -> AudioObjectID? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var listAddress = address(kAudioHardwarePropertyDefaultOutputDevice)
        var id: AudioObjectID = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &listAddress, 0, nil, &size, &id) == noErr,
              id != kAudioObjectUnknown else { return nil }
        return id
    }
}
