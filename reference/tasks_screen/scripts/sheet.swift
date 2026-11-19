// sheet <out.png> <cell> <in1> [in2 ...]: each image fitted into a cell over two backgrounds (dark left half, light right half), labelled by index
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let a = CommandLine.arguments
let out = a[1]; let cell = Int(a[2])!; let ins = Array(a[3...])
let cols = 4; let rows = (ins.count + cols - 1) / cols
let W = cols * cell, H = rows * cell
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
for (i, p) in ins.enumerated() {
  let cx = (i % cols) * cell, cy = H - (i / cols + 1) * cell
  ctx.setFillColor(CGColor(red: 0.18, green: 0.2, blue: 0.24, alpha: 1)); ctx.fill(CGRect(x: cx, y: cy, width: cell / 2, height: cell))
  ctx.setFillColor(CGColor(red: 0.55, green: 0.42, blue: 0.4, alpha: 1)); ctx.fill(CGRect(x: cx + cell / 2, y: cy, width: cell / 2, height: cell))
  guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { continue }
  let s = min(Double(cell - 8) / Double(img.width), Double(cell - 8) / Double(img.height))
  let w = Double(img.width) * s, h = Double(img.height) * s
  ctx.interpolationQuality = .high
  ctx.draw(img, in: CGRect(x: Double(cx) + (Double(cell) - w) / 2, y: Double(cy) + (Double(cell) - h) / 2, width: w, height: h))
  ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 0, alpha: 1)); ctx.stroke(CGRect(x: cx, y: cy, width: cell, height: cell))
  print("\(i): \(p.split(separator: "/").suffix(2).joined(separator: "/")) \(img.width)x\(img.height)")
}
let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dst, ctx.makeImage()!, nil); CGImageDestinationFinalize(dst)
