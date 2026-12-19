// usage: satcut <src.jpg> <out-base> <maxSide>  - keeps coloured pixels (e.g. terracotta) and drops the pale grey/white ground
import Foundation
import CoreGraphics
import CoreImage
import ImageIO
import UniformTypeIdentifiers
let a = CommandLine.arguments
let s0 = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!
let img = CGImageSourceCreateImageAtIndex(s0, 0, nil)!
let W = img.width, H = img.height, maxSide = Int(a[3])!
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
let p = ctx.data!.assumingMemoryBound(to: UInt8.self)
var al = [UInt8](repeating: 0, count: W * H)
for i in 0..<(W * H) {
  let r = Double(p[i*4]), g = Double(p[i*4+1]), b = Double(p[i*4+2])
  let mx = max(r, g, b), mn = min(r, g, b); let sat = mx > 0 ? (mx - mn) / mx : 0
  al[i] = UInt8(max(0, min(1, (sat - 0.16) / 0.08)) * 255)
}
// smooth + hard threshold for a crisp edge, after a small open to drop specks
let gray = CGColorSpaceCreateDeviceGray()
let gimg = CGImage(width: W, height: H, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: W, space: gray, bitmapInfo: CGBitmapInfo(rawValue: 0), provider: CGDataProvider(data: Data(al) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
var ci = CIImage(cgImage: gimg).clampedToExtent()
ci = ci.applyingFilter("CIMorphologyMinimum", parameters: ["inputRadius": 2.0]).applyingFilter("CIMorphologyMaximum", parameters: ["inputRadius": 2.0])
ci = ci.applyingFilter("CIGaussianBlur", parameters: ["inputRadius": 1.5]).cropped(to: CGRect(x: 0, y: 0, width: W, height: H))
var out = [UInt8](repeating: 0, count: W * H)
CIContext(options: [.workingColorSpace: NSNull()]).render(ci, toBitmap: &out, rowBytes: W, bounds: CGRect(x: 0, y: 0, width: W, height: H), format: .L8, colorSpace: nil)
var x0 = W, x1 = 0, y0 = H, y1 = 0
for i in 0..<(W * H) { let v = max(0, min(1, (Double(out[i]) - 110) / 35)); al[i] = UInt8(v * 255); if al[i] > 128 { let x = i % W, y = i / W; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
x0 = max(0, x0 - 4); y0 = max(0, y0 - 4); x1 = min(W - 1, x1 + 4); y1 = min(H - 1, y1 + 4)
let cw = x1 - x0 + 1, ch = y1 - y0 + 1, sc = min(1.0, Double(maxSide) / Double(max(cw, ch)))
let ow = Int(Double(cw) * sc), oh = Int(Double(ch) * sc)
func write(_ i: CGImage, _ path: String, _ t: UTType) { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, t.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary); CGImageDestinationFinalize(d) }
let crop = img.cropping(to: CGRect(x: x0, y: y0, width: cw, height: ch))!
let cc = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
cc.interpolationQuality = .high; cc.draw(crop, in: CGRect(x: 0, y: 0, width: ow, height: oh))
var md = [UInt8](repeating: 0, count: cw * ch * 4)
for y in 0..<ch { for x in 0..<cw { md[(y * cw + x) * 4 + 3] = al[(y + y0) * W + (x + x0)] } }
let mimg = CGImage(width: cw, height: ch, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: cw * 4, space: cs, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: CGDataProvider(data: Data(md) as CFData)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
let mc = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
mc.interpolationQuality = .high; mc.draw(mimg, in: CGRect(x: 0, y: 0, width: ow, height: oh))
let pc = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
pc.setFillColor(CGColor(red: 0.93, green: 0.90, blue: 0.86, alpha: 1)); pc.fill(CGRect(x: 0, y: 0, width: ow, height: oh))
pc.saveGState(); pc.clip(to: CGRect(x: 0, y: 0, width: ow, height: oh), mask: mc.makeImage()!); pc.draw(cc.makeImage()!, in: CGRect(x: 0, y: 0, width: ow, height: oh)); pc.restoreGState()
write(cc.makeImage()!, a[2] + ".jpg", .jpeg); write(mc.makeImage()!, a[2] + "-mask.png", .png); write(pc.makeImage()!, a[2] + "-preview.jpg", .jpeg)
print("out", ow, oh)
