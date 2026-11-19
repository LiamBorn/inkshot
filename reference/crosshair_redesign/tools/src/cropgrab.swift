import AVFoundation
import AppKit
// usage: cropgrab <video> <outdir> <step s> <start> <end> <x0> <y0> <w> <h>   (pixels in the video's natural size)
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let out = a[2]; let step = Double(a[3])!; let start = Double(a[4])!
let end = min(Double(a[5])!, CMTimeGetSeconds(asset.duration))
let rect = CGRect(x: Double(a[6])!, y: Double(a[7])!, width: Double(a[8])!, height: Double(a[9])!)
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
var t = start; var i = 0
while t <= end {
    if let cg = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 6000), actualTime: nil),
       let c = cg.cropping(to: rect) {
        let rep = NSBitmapImageRep(cgImage: c)
        let data = rep.representation(using: .png, properties: [:])!
        try! data.write(to: URL(fileURLWithPath: String(format: "%@/c%04d_%07.3f.png", out, i, t)))
    }
    t += step; i += 1
}
print("wrote", i)
