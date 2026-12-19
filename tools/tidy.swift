import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// tidy in.jpg out.jpg [keep:x0,y0,x1,y1 ...] [clear:x0,y0,x1,y1 ...]  (grey ink map, white = glass)
// keep: only these areas keep ink; clear: these areas lose ink; faint grey (< 14% ink) is dropped.
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let W = im.width, H = im.height
let g = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
g.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
let p = g.data!.assumingMemoryBound(to: UInt8.self)
func rects(_ pre: String) -> [[Int]] { a.dropFirst(3).filter { $0.hasPrefix(pre) }.map { $0.dropFirst(pre.count).split(separator: ",").map { Int($0)! } } }
let keep = rects("keep:"), clr = rects("clear:")
func inR(_ r: [[Int]], _ x: Int, _ y: Int) -> Bool { r.contains { x >= $0[0] && x <= $0[2] && y >= $0[1] && y <= $0[3] } }
for y in 0..<H { for x in 0..<W { let i = y*W+x
  var ink = 255 - Int(p[i])
  if (!keep.isEmpty && !inR(keep, x, y)) || inR(clr, x, y) { ink = 0 }
  ink = max(0, min(255, (ink - 36) * 255 / 219))
  p[i] = UInt8(255 - ink) } }
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, g.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); CGImageDestinationFinalize(d)
