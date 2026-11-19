// tex2 runs <in> <row>                  alpha>128 run lengths along a row
// tex2 grid <in> <out> <cell>           checkerboard -> grid of squares: keep the source's opaque cells only in even cell-rows, paint them white
// tex2 flipx <in> <out>                 mirror left-right
// tex2 tile <in> <out> x y w h          crop a tile (top-left origin) — same as crop
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
func load(_ p: String) -> (Int, Int, [UInt8]) {
  let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!
  let img = CGImageSourceCreateImageAtIndex(src, 0, nil)!
  let w = img.width, h = img.height
  var px = [UInt8](repeating: 0, count: w * h * 4)
  let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
  return (w, h, px)
}
func save(_ p: String, _ w: Int, _ h: Int, _ px: [UInt8]) {
  var buf = px
  let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: p) as CFURL, UTType.png.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(dst, ctx.makeImage()!, nil); CGImageDestinationFinalize(dst); print("wrote \(p) \(w)x\(h)")
}
let a = CommandLine.arguments
let (w, h, px) = load(a[2])
switch a[1] {
case "runs":
  let y = Int(a[3])!; var runs: [String] = []; var cur = px[(y*w)*4+3] > 128; var n = 0
  for x in 0..<w { let on = px[(y*w+x)*4+3] > 128; if on == cur { n += 1 } else { runs.append("\(cur ? "on" : "off")\(n)"); cur = on; n = 1 } }
  runs.append("\(cur ? "on" : "off")\(n)"); print("size \(w)x\(h) row \(y): " + runs.prefix(30).joined(separator: " "))
case "grid":
  let cell = Int(a[4])!; var out = [UInt8](repeating: 0, count: w*h*4)
  for y in 0..<h where (y / cell) % 2 == 0 { for x in 0..<w { let al = px[(y*w+x)*4+3]; let i = (y*w+x)*4; out[i] = al; out[i+1] = al; out[i+2] = al; out[i+3] = al } }
  save(a[3], w, h, out)
case "flipx":
  var out = [UInt8](repeating: 0, count: w*h*4)
  for y in 0..<h { for x in 0..<w { for c in 0..<4 { out[(y*w+x)*4+c] = px[(y*w+(w-1-x))*4+c] } } }
  save(a[3], w, h, out)
default: print("?")
}
