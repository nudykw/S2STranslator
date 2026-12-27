import CoreAudio
import Foundation

func addr(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector,
                               mScope: kAudioObjectPropertyScopeGlobal,
                               mElement: kAudioObjectPropertyElementMain)
}

func listDevices() -> [AudioObjectID] {
    var address = addr(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(AudioObjectID(1), &address, 0, nil, &size) == noErr else { return [] }
    var devices = [AudioObjectID](repeating: kAudioObjectUnknown, count: Int(size) / MemoryLayout<AudioObjectID>.stride)
    guard AudioObjectGetPropertyData(AudioObjectID(1), &address, 0, nil, &size, &devices) == noErr else { return [] }
    return devices.filter { $0 != kAudioObjectUnknown }
}

func cfStringProp(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var address = addr(selector)
    var ref: Unmanaged<CFString>?
    var size: UInt32 = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &ref) == noErr, let ref else { return nil }
    return ref.takeRetainedValue() as String
}

let needle = "S2STrabslator Multi-Output".lowercased()
var target: AudioObjectID?
for id in listDevices() where (cfStringProp(id, kAudioDevicePropertyDeviceNameCFString) ?? "").lowercased().contains(needle) {
    target = id
}
guard let id = target else { print("aggregate not found"); exit(1) }
var address = addr(kAudioDevicePropertyNominalSampleRate)
var rate: Float64 = 48000
let status = AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<Float64>.size), &rate)
print("set 48000 Hz: status=\(status)")
var current: Float64 = 0
var size: UInt32 = UInt32(MemoryLayout<Float64>.size)
_ = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &current)
print("current rate: \(current) Hz")
