import CoreAudio
import Foundation

func addr(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: s, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
}
func listDevices() -> [AudioObjectID] {
    var a = addr(kAudioHardwarePropertyDevices); var size: UInt32 = 0
    AudioObjectGetPropertyDataSize(AudioObjectID(1), &a, 0, nil, &size)
    var d = [AudioObjectID](repeating: kAudioObjectUnknown, count: Int(size)/MemoryLayout<AudioObjectID>.stride)
    AudioObjectGetPropertyData(AudioObjectID(1), &a, 0, nil, &size, &d)
    return d.filter { $0 != kAudioObjectUnknown }
}
func name(_ id: AudioObjectID) -> String {
    var a = addr(kAudioDevicePropertyDeviceNameCFString); var ref: Unmanaged<CFString>?
    var size: UInt32 = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &ref) == noErr, let ref else { return "?" }
    return ref.takeRetainedValue() as String
}
func rate(_ id: AudioObjectID) -> Float64 {
    var a = addr(kAudioDevicePropertyNominalSampleRate); var r: Float64 = 0
    var size: UInt32 = UInt32(MemoryLayout<Float64>.size)
    guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &r) == noErr else { return -1 }
    return r
}
for id in listDevices() { print("\(name(id)): \(rate(id)) Hz") }
