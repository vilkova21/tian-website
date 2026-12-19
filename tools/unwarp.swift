import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// unwarp photo.jpg out.png TLx TLy TRx TRy BRx BRy BLx BLy W H
// Bilinear unwarp of one glass wall (same mapping cube.js uses), ink made transparent the same way.
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let q = (3...10).map { Double(a[$0])! }
let W = Int(a[11])!, H = Int(a[12])!
let IW = im.width, IH = im.height
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let c = CGContext(data: nil, width: IW, height: IH, bitsPerComponent: 8, bytesPerRow: IW*4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.draw(im, in: CGRect(x: 0, y: 0, width: IW, height: IH))
let p = c.data!.assumingMemoryBound(to: UInt8.self)
// photo coords: q were measured on an 1800x1200 version; scale to actual
let sx = Double(IW) / 1800, sy = Double(IH) / 1200
let o = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let op = o.data!.assumingMemoryBound(to: UInt8.self)
func samp(_ x: Double, _ y: Double) -> (Double, Double, Double) {
  let x0 = max(0, min(IW-2, Int(x))), y0 = max(0, min(IH-2, Int(y))); let fx = x - Double(x0), fy = y - Double(y0)
  var r = [0.0, 0.0, 0.0]
  for k in 0..<3 {
    let v00 = Double(p[(y0*IW+x0)*4+k]), v10 = Double(p[(y0*IW+x0+1)*4+k]), v01 = Double(p[((y0+1)*IW+x0)*4+k]), v11 = Double(p[((y0+1)*IW+x0+1)*4+k])
    r[k] = (v00*(1-fx)+v10*fx)*(1-fy) + (v01*(1-fx)+v11*fx)*fy }
  return (r[0], r[1], r[2]) }
for j in 0..<H { for i in 0..<W {
  let s = Double(i) / Double(W-1), v = Double(j) / Double(H-1)
  let tx = q[0] + (q[2]-q[0])*s, ty = q[1] + (q[3]-q[1])*s
  let bx = q[6] + (q[4]-q[6])*s, by = q[7] + (q[5]-q[7])*s
  let X = (tx + (bx-tx)*v) * sx, Y = (ty + (by-ty)*v) * sy
  let (r, g, b) = samp(X, Y)
  let lum = 0.3*r + 0.59*g + 0.11*b, sat = max(r, g, b) - min(r, g, b)
  var al = min(1, max(0, (205 - lum) / 120)); if sat > 38 { al = 0 }
  let k = (j*W+i)*4
  op[k] = UInt8(28*al); op[k+1] = UInt8(28*al); op[k+2] = UInt8(28*al); op[k+3] = UInt8(255*al)
}}
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, o.makeImage()!, nil); CGImageDestinationFinalize(d)
