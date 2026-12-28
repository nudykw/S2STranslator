import AppKit
import Foundation
import Vision

/// OCR a PNG with macOS Vision: prints "x y w h<TAB>text" per recognized line
/// (normalized coordinates, origin bottom-left), sorted top-to-bottom.
/// Usage: swiftc -O tools/ocr.swift -o /tmp/ocr && /tmp/ocr <image>

guard CommandLine.arguments.count >= 2 else {
    FileHandle.standardError.write(Data("usage: ocr <image>\n".utf8))
    exit(2)
}
let path = CommandLine.arguments[1]
guard let img = NSImage(contentsOfFile: path),
      let tiff = img.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let cg = rep.cgImage else {
    FileHandle.standardError.write(Data("cannot load image: \(path)\n".utf8))
    exit(1)
}
let req = VNRecognizeTextRequest()
req.recognitionLevel = .accurate
req.usesLanguageCorrection = true
req.recognitionLanguages = ["ru-RU", "uk-UA", "en-US"]
let handler = VNImageRequestHandler(cgImage: cg, options: [:])
do {
    try handler.perform([req])
} catch {
    FileHandle.standardError.write(Data("vision error: \(error)\n".utf8))
    exit(1)
}
let lines = (req.results ?? []).compactMap { obs -> (Double, Double, String)? in
    guard let c = obs.topCandidates(1).first else { return nil }
    return (1.0 - obs.boundingBox.origin.y, obs.boundingBox.origin.x, c.string)
}.sorted { $0.0 < $1.0 }
for (y, x, text) in lines {
    print(String(format: "%.2f %.2f\t%@", y, x, text))
}
