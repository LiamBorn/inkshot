// Texture prep for plan frames: CoreGraphics in, white-on-transparent PNG out (PIL works too, with plain python3).
//   tex_prep info <in>                              size, alpha bbox, stripe runs along the bbox's middle row
//   tex_prep lum2alpha <in> <out> [gain] [cut]      white pixels whose alpha = luminance * gain (below cut = 0)
//   tex_prep crop <in> <out> x y w h                crop (top-left origin)
//   tex_prep rot180 <in> <out>                      turn half a circle
//   tex_prep fade <in> <out> <side> <from> <to>     multiply alpha by a linear ramp: side l|r|t|b, from/to 0..1 of the size
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

func load(_ p: String) -> (w: Int, h: Int, px: [UInt8]) {
  guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil),
        let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("cannot read \(p)") }
  let w = img.width, h = img.height
  var px = [UInt8](repeating: 0, count: w * h * 4)
  let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
  return (w, h, px)
}

func save(_ p: String, _ w: Int, _ h: Int, _ px: [UInt8]) {
  var buf = px
  let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let img = ctx.makeImage()!
  let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: p) as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(dst, img, nil)
  if !CGImageDestinationFinalize(dst) { fatalError("cannot write \(p)") }
  print("wrote \(p) \(w)x\(h)")
}

let a = CommandLine.arguments
guard a.count >= 3 else { print("usage: see the header"); exit(1) }
let (w, h, px) = load(a[2])

switch a[1] {
case "info":
  var x0 = w, y0 = h, x1 = -1, y1 = -1, opaque = 0
  for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 16 { opaque += 1; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
  print("size \(w)x\(h)  alpha>16 bbox \(x0),\(y0) \(x1 - x0 + 1)x\(y1 - y0 + 1)  coverage \(String(format: "%.2f", Double(opaque) / Double(w * h)))")
  if x1 >= 0 {
    let ym = (y0 + y1) / 2
    // light = alpha and brightness both high (works for white-on-clear and white-on-black)
    func on(_ x: Int) -> Bool { let i = (ym * w + x) * 4; return px[i + 3] > 128 && Int(px[i]) + Int(px[i + 1]) + Int(px[i + 2]) > 384 }
    var runs: [String] = [], cur = on(x0), len = 0
    for x in x0...x1 { if on(x) == cur { len += 1 } else { runs.append("\(cur ? "on" : "off")\(len)"); cur = on(x); len = 1 } }
    runs.append("\(cur ? "on" : "off")\(len)")
    print("row \(ym) runs: " + runs.prefix(40).joined(separator: " "))
  }
case "lum2alpha":
  let gain = a.count > 4 ? Double(a[4])! : 1, cut = a.count > 5 ? Double(a[5])! : 0
  var out = [UInt8](repeating: 0, count: w * h * 4)
  for i in 0..<(w * h) {
    let r = Double(px[i * 4]), g = Double(px[i * 4 + 1]), b = Double(px[i * 4 + 2]), al = Double(px[i * 4 + 3]) / 255
    let lum = (0.299 * r + 0.587 * g + 0.114 * b) / max(al, 1e-6) / 255   // un-premultiply
    var v = lum < cut ? 0 : min(1, lum * gain) * al
    v = max(0, min(1, v))
    let A = UInt8(v * 255)
    out[i * 4] = A; out[i * 4 + 1] = A; out[i * 4 + 2] = A; out[i * 4 + 3] = A   // premultiplied white
  }
  save(a[3], w, h, out)
case "crop":
  let cx = Int(a[4])!, cy = Int(a[5])!, cw = Int(a[6])!, ch = Int(a[7])!
  var out = [UInt8](repeating: 0, count: cw * ch * 4)
  for y in 0..<ch { for x in 0..<cw { for k in 0..<4 { out[(y * cw + x) * 4 + k] = px[((y + cy) * w + (x + cx)) * 4 + k] } } }
  save(a[3], cw, ch, out)
case "rot180":
  var out = [UInt8](repeating: 0, count: w * h * 4)
  for y in 0..<h { for x in 0..<w { for k in 0..<4 { out[((h - 1 - y) * w + (w - 1 - x)) * 4 + k] = px[(y * w + x) * 4 + k] } } }
  save(a[3], w, h, out)
case "fade":
  let side = a[4], f0 = Double(a[5])!, f1 = Double(a[6])!
  var out = px
  for y in 0..<h { for x in 0..<w {
    let u: Double = side == "l" ? Double(x) / Double(w) : side == "r" ? 1 - Double(x) / Double(w) : side == "t" ? Double(y) / Double(h) : 1 - Double(y) / Double(h)
    let m = max(0, min(1, (u - f0) / (f1 - f0)))
    for k in 0..<4 { out[(y * w + x) * 4 + k] = UInt8(Double(px[(y * w + x) * 4 + k]) * m) }
  } }
  save(a[3], w, h, out)
default:
  print("unknown command \(a[1])"); exit(1)
}
