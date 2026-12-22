import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// feet5 in.jpg out.jpg visL visR : clears the photographed feet, shadows and table under the dish,
// then draws two matte clay balls of fixed size and place, showing visL / visR pixels below the underside.
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let FW = im.width, H = im.height, W = FW/2
let c = CGContext(data: nil, width: FW, height: H, bitsPerComponent: 8, bytesPerRow: FW*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.draw(im, in: CGRect(x: 0, y: 0, width: FW, height: H))
let p = c.data!.assumingMemoryBound(to: UInt8.self)
func m(_ x: Int, _ y: Int) -> Int { Int(p[(y*FW + W + x)*4]) }
func setm(_ x: Int, _ y: Int, _ v: UInt8) { let i = (y*FW + W + x)*4; p[i] = v; p[i+1] = v; p[i+2] = v }
func px(_ x: Int, _ y: Int) -> (Int, Int, Int) { let i = (y*FW + x)*4; return (Int(p[i]), Int(p[i+1]), Int(p[i+2])) }
let vis = [Double(a[3])!, Double(a[4])!]
let cxs = [207.0, 520.0], rs = [54.0, 66.0]
// 1) clear under the body from 150 to 600
let stripOn = a.count > 5 && a[5] == "1"
for x in 250...450 where stripOn {
  var y = H - 1; while y > H/3 && m(x, y) < 40 { setm(x, y, 0); y -= 1 }
  var k = 0
  while k < 30 && y > H/3 && m(x, y) >= 40 {
    let (r, g, b) = px(x, y); let l = (r*3 + g*6 + b)/10
    if !((l < 100 && r > b + 12) || m(x, y) < 220) { break }
    setm(x, y, 0); y -= 1; k += 1
  }
}
func under0(_ x: Int) -> Int { var y = H - 1; while y > 0 && m(x, y) < 128 { y -= 1 }; return y }
// in each foot's zone, everything below the line joining the underside on either side of the zone goes
for k in 0..<2 {
  let x0 = Int(cxs[k] - rs[k]) - 8, x1 = Int(cxs[k] + rs[k]) + 8
  func side(_ xs: [Int]) -> Double { let v = xs.map { under0($0) }.sorted(); return Double(v[v.count / 2]) }
  let yl = side(Array(x0-10...x0-2)), yr = side(Array(x1+2...x1+10))
  for x in x0...x1 { let ceil = yl + (yr - yl) * Double(x - x0) / Double(x1 - x0)
    for y in max(0, Int(ceil) + 2)..<H { setm(x, y, 0) } }
}
func under(_ x: Int) -> Int { var y = H - 1; while y > 0 && m(x, y) < 128 { y -= 1 }; return y }
var und = [Int](repeating: 0, count: W); for x in 0..<W { und[x] = under(x) }
for k in 0..<2 where vis[k] > 0 {
  let cx = cxs[k], r = rs[k]
  var us: [Int] = []; for x in Int(cx - r * 0.5)...Int(cx + r * 0.5) { us.append(under(x)) }
  us.sort(); let U = Double(us[us.count / 2])
  let cy = U + vis[k] - r
  for y in max(0, Int(cy - r) - 2)..<min(H, Int(cy + r) + 3) { for x in max(0, Int(cx - r) - 2)...min(W - 1, Int(cx + r) + 2) {
    let dx = Double(x) + 0.5 - cx, dy = Double(y) + 0.5 - cy, d = sqrt(dx*dx + dy*dy)
    var cov = max(0, min(1, r - d + 0.5)); if cov <= 0 { continue }
    cov *= max(0, min(1, Double(y - und[x]) + 1.5)); if cov <= 0 { continue }  // only below the dish
    let nx = dx / r, ny = dy / r, nz = sqrt(max(0, 1 - nx*nx - ny*ny))
    let lam = max(0, -0.35 * nx - 0.25 * ny + 0.9 * nz)
    var shade = 0.55 + 0.5 * lam
    let below = Double(y) - U; if below < r * 0.35 { shade *= 0.7 + 0.3 * max(0, below) / (r * 0.35) }  // shadow of the dish on the top of the ball
    let ball = [104.0 * shade, 72.0 * shade, 48.0 * shade]
    let mb = Double(m(x, y)) / 255, outA = mb + (1 - mb) * cov
    let i = (y*FW + x)*4
    for ch in 0..<3 { let v = (Double(p[i+ch]) * mb + ball[ch] * cov * (1 - mb)) / max(outA, 0.001); p[i+ch] = UInt8(max(0, min(255, v))) }
    setm(x, y, UInt8(outA * 255))
  } }
}
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary); CGImageDestinationFinalize(d)
