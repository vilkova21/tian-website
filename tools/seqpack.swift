// usage: seqpack <cutdir> <outdir> <from> <to> <W> <H>
// each cut frame (f_NN.jpg + f_NN-mask.png) is placed width-fitted, centred, into W x H; written as [colour | mask] JPEG
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
let a = CommandLine.arguments
let dir = a[1], out = a[2], from = Int(a[3])!, to = Int(a[4])!, W = Int(a[5])!, H = Int(a[6])!
func load(_ p: String) -> CGImage { let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: p) as CFURL, nil)!; return CGImageSourceCreateImageAtIndex(s, 0, nil)! }
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
var k = 0
for i in from...to {
  let n = String(format: "%02d", i)
  let col = load("\(dir)/f_\(n).jpg"), msk = load("\(dir)/f_\(n)-mask.png")
  let s = Double(W) * 0.96 / Double(col.width)
  let dw = Double(col.width) * s, dh = Double(col.height) * s
  let r = CGRect(x: (Double(W) - dw) / 2, y: (Double(H) - dh) / 2, width: dw, height: dh)
  let ctx = CGContext(data: nil, width: W * 2, height: H, bitsPerComponent: 8, bytesPerRow: W * 8, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  ctx.interpolationQuality = .high
  ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: W * 2, height: H))
  // colour on the left, bled slightly past the mask so no dark fringe shows
  ctx.draw(col, in: r)
  // mask on the right: white where the piece is
  let m = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  m.interpolationQuality = .high
  m.clip(to: r, mask: msk); m.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1)); m.fill(r)
  ctx.draw(m.makeImage()!, in: CGRect(x: W, y: 0, width: W, height: H))
  let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(out)/d\(String(format: "%03d", k)).jpg") as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
  CGImageDestinationAddImage(d, ctx.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary); CGImageDestinationFinalize(d)
  k += 1
}
print("frames", k)
