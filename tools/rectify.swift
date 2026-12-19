import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// rectify in.jpg out.jpg : finds the big text panel's four border lines and warps the whole wall so that
// panel becomes an upright rectangle (sides perpendicular to the bottom).
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let W = im.width, H = im.height
let g = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
g.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
let p = g.data!.assumingMemoryBound(to: UInt8.self)
@inline(__always) func ink(_ x: Int, _ y: Int) -> Int { x < 0 || y < 0 || x >= W || y >= H ? 0 : 255 - Int(p[y*W+x]) }
// fit a line: vertical=true → x = m*y + c over rows [s0,s1], searching x in [w0,w1]
func fit(_ vertical: Bool, _ s0: Int, _ s1: Int, _ w0: Int, _ w1: Int) -> (Double, Double) {
  var pts: [(Double, Double)] = []
  for s in stride(from: s0, to: s1, by: 4) {
    var best = -1, bp = 0
    for w in w0...w1 { var sum = 0; for k in -7...7 { sum += vertical ? ink(w, s+k) : ink(s+k, w) }   // a long run along the line
      if sum > best { best = sum; bp = w } }
    if best > 15*150 { pts.append((Double(s), Double(bp))) } }
  func ls(_ P: [(Double, Double)]) -> (Double, Double) {
    let n = Double(P.count); let sx = P.reduce(0) { $0 + $1.0 }, sy = P.reduce(0) { $0 + $1.1 }
    let sxx = P.reduce(0) { $0 + $1.0*$1.0 }, sxy = P.reduce(0) { $0 + $1.0*$1.1 }
    let m = (n*sxy - sx*sy)/(n*sxx - sx*sx); return (m, (sy - m*sx)/n) }
  var (m, c) = ls(pts)
  for _ in 0..<3 { let inl = pts.filter { abs($0.1 - (m*$0.0 + c)) < 5 }; if inl.count > 10 { (m, c) = ls(inl) } }
  print(vertical ? "v" : "h", String(format: "m=%.4f c=%.1f n=%d", m, c, pts.count)); return (m, c) }
let L = fit(true, 600, 1850, 40, 110), R = fit(true, 600, 1800, 1220, 1360)
let T = fit(false, 120, 1200, 500, 560), B = fit(false, 120, 1150, 1860, 2040)
// intersections: vertical x = m*y + c ; horizontal y = m*x + c
func cross(_ v: (Double, Double), _ h: (Double, Double)) -> (Double, Double) {
  // y = hm*(vm*y + vc) + hc → y(1 - hm*vm) = hm*vc + hc
  let y = (h.0*v.1 + h.1)/(1 - h.0*v.0); return (v.0*y + v.1, y) }
let tl = cross(L, T), tr = cross(R, T), br = cross(R, B), bl = cross(L, B)
print("quad", tl, tr, br, bl)
let q = [tl.0, tl.1, tr.0, tr.1, br.0, br.1, bl.0, bl.1]
let (qx0,qy0,qx1,qy1,qx2,qy2,qx3,qy3) = (q[0],q[1],q[2],q[3],q[4],q[5],q[6],q[7])
let dx1 = qx1-qx2, dx2 = qx3-qx2, dx3 = qx0-qx1+qx2-qx3, dy1 = qy1-qy2, dy2 = qy3-qy2, dy3 = qy0-qy1+qy2-qy3
let den = dx1*dy2 - dx2*dy1; let gg = (dx3*dy2 - dx2*dy3)/den, hh = (dx1*dy3 - dx3*dy1)/den
let A = qx1-qx0+gg*qx1, Bc = qx3-qx0+hh*qx3, C = qx0, D = qy1-qy0+gg*qy1, E = qy3-qy0+hh*qy3, F = qy0
// inverse of the square→quad map, to see where the far (right) panel's outer edge lands
let M = [[A, Bc, C], [D, E, F], [gg, hh, 1.0]]
func inv3(_ m: [[Double]]) -> [[Double]] {
  let a = m[0][0], b = m[0][1], c = m[0][2], d = m[1][0], e = m[1][1], f = m[1][2], g2 = m[2][0], h2 = m[2][1], i2 = m[2][2]
  let det = a*(e*i2 - f*h2) - b*(d*i2 - f*g2) + c*(d*h2 - e*g2)
  return [[(e*i2-f*h2)/det, (c*h2-b*i2)/det, (b*f-c*e)/det], [(f*g2-d*i2)/det, (a*i2-c*g2)/det, (c*d-a*f)/det], [(d*h2-e*g2)/det, (b*g2-a*h2)/det, (a*e-b*d)/det]] }
let Mi = inv3(M)
func toUV(_ x: Double, _ y: Double) -> (Double, Double) { let w = Mi[2][0]*x + Mi[2][1]*y + Mi[2][2]
  return ((Mi[0][0]*x + Mi[0][1]*y + Mi[0][2])/w, (Mi[1][0]*x + Mi[1][1]*y + Mi[1][2])/w) }
let farX = Double(a.count > 3 ? a[3] : "2010")!
let uR = max(toUV(farX, 500).0, toUV(farX, 1880).0), vB = max(toUV(farX, 1880).1, 1.0)
let uT = min(toUV(1700, 480).1, 0.0)
// panel keeps its own width/height ratio; everything is scaled to fit, sitting on the bottom of the wall
let pw = ((tr.0-tl.0) + (br.0-bl.0))/2, ph = ((bl.1-tl.1) + (br.1-tr.1))/2
let left = 50.0, bottom = 2015.0
let sc = min((2040 - left)/(uR*pw), (bottom - 20)/((vB - uT)*ph))
let x0 = left, x1 = left + pw*sc, y1 = bottom - (vB - 1)*ph*sc, y0 = y1 - ph*sc
print("scale", sc, "uR", uR, "vB", vB)
let o = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
let op = o.data!.assumingMemoryBound(to: UInt8.self)
for y in 0..<H { for x in 0..<W {
  let u = (Double(x)+0.5 - x0)/(x1 - x0), v = (Double(y)+0.5 - y0)/(y1 - y0)
  let w = gg*u + hh*v + 1; let sx = (A*u + Bc*v + C)/w - 0.5, sy = (D*u + E*v + F)/w - 0.5
  let xi = Int(floor(sx)), yi = Int(floor(sy))
  if xi < 0 || yi < 0 || xi >= W-1 || yi >= H-1 { op[y*W+x] = 255; continue }
  let fx = sx - Double(xi), fy = sy - Double(yi); let i = yi*W + xi
  let val = (Double(p[i])*(1-fx) + Double(p[i+1])*fx)*(1-fy) + (Double(p[i+W])*(1-fx) + Double(p[i+W+1])*fx)*fy
  op[y*W+x] = UInt8(max(0, min(255, val.rounded()))) } }
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, o.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); CGImageDestinationFinalize(d)
