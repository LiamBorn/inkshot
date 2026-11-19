// Decodes a video range sequentially (AVAssetReader) into JPEG frames at a fixed rate and size.
//   swiftc -O vframes.swift -o vframes && ./vframes <video> <outDir> <fps> <start> <end> <width> <height>
// Frame i (f00000.jpg ..., the names mk.js seq() loads) is the newest source frame at or before start + i / fps, scaled to fill (cropped).
import AVFoundation
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

let a = CommandLine.arguments
guard a.count >= 8 else { print("usage: vframes video outDir fps start end width height"); exit(1) }
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let outDir = URL(fileURLWithPath: a[2])
let fps = Double(a[3])!, start = Double(a[4])!, end = Double(a[5])!
let W = Int(a[6])!, H = Int(a[7])!
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
guard let track = asset.tracks(withMediaType: .video).first else { print("no video track"); exit(1) }
let reader = try AVAssetReader(asset: asset)
reader.timeRange = CMTimeRange(start: CMTime(seconds: max(0, start - 0.5), preferredTimescale: 600),
                               end: CMTime(seconds: end + 0.2, preferredTimescale: 600))
let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(output)
reader.startReading()
let ctx = CIContext()
let space = CGColorSpaceCreateDeviceRGB()
var index = 0
var last: CGImage? = nil
func scaled(_ image: CIImage) -> CGImage? {
    let e = image.extent
    let s = max(Double(W) / e.width, Double(H) / e.height)
    let t = image.transformed(by: CGAffineTransform(scaleX: s, y: s))
    let x = (t.extent.width - Double(W)) / 2, y = (t.extent.height - Double(H)) / 2
    return ctx.createCGImage(t, from: CGRect(x: t.extent.minX + x, y: t.extent.minY + y, width: Double(W), height: Double(H)))
}
func write(_ image: CGImage) {
    let url = outDir.appendingPathComponent(String(format: "f%05d.jpg", index))
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
    CGImageDestinationFinalize(dest)
    index += 1
}
let total = Int(((end - start) * fps).rounded())
while index < total, let sample = output.copyNextSampleBuffer() {
    let t = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
    guard let pb = CMSampleBufferGetImageBuffer(sample) else { continue }
    // emit every output frame whose time falls before this source frame, using the previous source frame
    while index < total && start + Double(index) / fps < t, let prev = last { write(prev) }
    last = scaled(CIImage(cvPixelBuffer: pb))
}
while index < total, let prev = last { write(prev) }
print("frames", index)
