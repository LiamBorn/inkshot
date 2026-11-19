import AVFoundation
import AppKit
// usage: framegrab <video> <outdir> <step seconds> [start] [end]   (env MAXW = longest side, default 960)
// Writes f0000_00.000.jpg ... (index + time). Exact frames: zero time tolerance.
let args = CommandLine.arguments
let url = URL(fileURLWithPath: args[1])
let out = args[2]
let step = Double(args[3])!
let asset = AVURLAsset(url: url)
let duration = CMTimeGetSeconds(asset.duration)
let start = args.count > 4 ? Double(args[4])! : 0
let end = args.count > 5 ? min(Double(args[5])!, duration) : duration
let track = asset.tracks(withMediaType: .video).first!
print("duration", duration, "size", track.naturalSize, "fps", track.nominalFrameRate)
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
gen.maximumSize = CGSize(width: Double(ProcessInfo.processInfo.environment["MAXW"] ?? "960")!, height: Double(ProcessInfo.processInfo.environment["MAXW"] ?? "960")!)
var t = start
var i = 0
while t <= end {
    if let cg = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
        let rep = NSBitmapImageRep(cgImage: cg)
        let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8])!
        try! data.write(to: URL(fileURLWithPath: String(format: "%@/f%04d_%06.3f.jpg", out, i, t)))
    }
    t += step; i += 1
}
