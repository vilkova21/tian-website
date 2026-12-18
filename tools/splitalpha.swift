import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// splitalpha in.png out.jpg outmask.png maxside : colour as JPEG (on the page's paper colour) + alpha-only PNG for CSS mask-image
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let mx = Double(a[4])!; let s = min(1, mx / Double(max(im.width, im.height)))
let W = Int(Double(im.width)*s), H = Int(Double(im.height)*s)
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.interpolationQuality = .high; c.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
let p = c.data!.assumingMemoryBound(to: UInt8.self)
let col = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let q = col.data!.assumingMemoryBound(to: UInt8.self)
let m = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let r = m.data!.assumingMemoryBound(to: UInt8.self)
let bg: [Double] = [236, 230, 220]
for i in 0..<(W*H) { let al = Double(p[i*4+3]) / 255
  for k in 0..<3 { let fg = al > 0.01 ? Double(p[i*4+k]) / al : bg[k]; q[i*4+k] = UInt8(max(0, min(255, al > 0.01 ? fg : bg[k]))) }
  q[i*4+3] = 255; r[i*4] = 0; r[i*4+1] = 0; r[i*4+2] = 0; r[i*4+3] = p[i*4+3] }
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, col.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.84] as CFDictionary); CGImageDestinationFinalize(d)
let d2 = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[3]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d2, m.makeImage()!, nil); CGImageDestinationFinalize(d2)
