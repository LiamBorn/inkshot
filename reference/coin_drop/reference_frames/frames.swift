import AVFoundation
import AppKit
// usage: frames <video> <outdir> <start s> <end s> <step s> [maxWidth]
let a = CommandLine.arguments
let url = URL(fileURLWithPath: a[1])
let out = a[2]
let start = Double(a[3])!, end = Double(a[4])!, step = Double(a[5])!
let maxW = a.count > 6 ? Double(a[6])! : 0
let asset = AVURLAsset(url: url)
let track = asset.tracks(withMediaType: .video).first!
print("duration", CMTimeGetSeconds(asset.duration), "fps", track.nominalFrameRate, "size", track.naturalSize)
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
if maxW > 0 { gen.maximumSize = CGSize(width: maxW, height: maxW) }
var t = start
var i = 0
while t <= min(end, CMTimeGetSeconds(asset.duration)) {
  let time = CMTime(seconds: t, preferredTimescale: 600)
  if let cg = try? gen.copyCGImage(at: time, actualTime: nil) {
    let rep = NSBitmapImageRep(cgImage: cg)
    let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])!
    let name = String(format: "%@/f_%05.2f.jpg", out, t)
    try! data.write(to: URL(fileURLWithPath: name))
  }
  t += step; i += 1
}
print("wrote", i)
