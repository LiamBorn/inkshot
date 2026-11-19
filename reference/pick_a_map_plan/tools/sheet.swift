import AVFoundation
import AppKit
// usage: sheet <video> <out.jpg> <start s> <end s> <step s> <cols> <cellW> [cx cy cw ch] (crop, 0..1 of the frame)
let a = CommandLine.arguments
let url = URL(fileURLWithPath: a[1])
let out = a[2]
let start = Double(a[3])!, end = Double(a[4])!, step = Double(a[5])!
let cols = Int(a[6])!
let cellW = CGFloat(Double(a[7])!)
var crop = CGRect(x: 0, y: 0, width: 1, height: 1)
if a.count > 11 {
  crop = CGRect(x: Double(a[8])!, y: Double(a[9])!, width: Double(a[10])!, height: Double(a[11])!)
}
let asset = AVURLAsset(url: url)
let gen = AVAssetImageGenerator(asset: asset)
gen.appliesPreferredTrackTransform = true
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
let dur = CMTimeGetSeconds(asset.duration)
var times: [Double] = []
var t = start
while t <= min(end, dur) + 1e-6 { times.append(t); t += step }
var images: [(Double, CGImage)] = []
for tt in times {
  if let cg = try? gen.copyCGImage(at: CMTime(seconds: tt, preferredTimescale: 6000), actualTime: nil) {
    let W = CGFloat(cg.width), H = CGFloat(cg.height)
    let r = CGRect(x: crop.minX * W, y: crop.minY * H, width: crop.width * W, height: crop.height * H).integral
    if let c = cg.cropping(to: r) { images.append((tt, c)) }
  }
}
guard let first = images.first?.1 else { print("no frames"); exit(1) }
let cellH = (cellW * CGFloat(first.height) / CGFloat(first.width)).rounded()
let rows = (images.count + cols - 1) / cols
let labelH: CGFloat = 18
let W = Int(cellW) * cols, H = Int(cellH + labelH) * rows
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0.1, green: 0.1, blue: 0.1, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
let nsctx = NSGraphicsContext(cgContext: ctx, flipped: false)
NSGraphicsContext.current = nsctx
for (i, (tt, img)) in images.enumerated() {
  let col = i % cols, row = i / cols
  let x = CGFloat(col) * cellW
  let yTop = CGFloat(H) - CGFloat(row) * (cellH + labelH)
  ctx.draw(img, in: CGRect(x: x, y: yTop - labelH - cellH, width: cellW, height: cellH))
  let s = String(format: "%.3fs", tt) as NSString
  s.draw(at: NSPoint(x: x + 4, y: yTop - labelH + 2), withAttributes: [.foregroundColor: NSColor.yellow, .font: NSFont.boldSystemFont(ofSize: 13)])
}
let cg = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: cg)
try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82])!.write(to: URL(fileURLWithPath: out))
print("frames", images.count, "sheet", W, H)
