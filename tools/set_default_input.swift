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
func hasInput(_ id: AudioObjectID) -> Bool {
    var a = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration, mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr, size > 0 else { return false }
    let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
    let bl = raw.bindMemory(to: AudioBufferList.self, capacity: 1)
    let ok = AudioObjectGetPropertyData(id, &a, 0, nil, &size, bl) == noErr
    var total = 0
    if ok { for i in 0..<Int(bl.pointee.mNumberBuffers) { total += Int(bl.advanced(by: i).pointee.mBuffers.mNumberChannels) } }
    raw.deallocate()
    return total > 0
}
let needle = CommandLine.arguments.count > 1 ? CommandLine.arguments[1].lowercased() : "macbook pro microphone"
var target: AudioObjectID?
for id in listDevices() where hasInput(id) && name(id).lowercased().contains(needle) { target = id; break }
guard let id0 = target else { print("input device not found"); exit(1) }
var id = id0
var a = addr(kAudioHardwarePropertyDefaultInputDevice)
let st = AudioObjectSetPropertyData(AudioObjectID(1), &a, 0, nil, UInt32(MemoryLayout<AudioObjectID>.size), &id)
print("default input -> \(name(id)): status=\(st)")
