import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// wallsep out.jpg SIZE ref.jpg x0 y0 x1 y1 x2 y2 x3 y3  other.jpg x0 y0 ... [other2.jpg ...]
// Corners are TL TR BR BL of the same glass wall, in each photo's own pixels.
// Each view is flattened with a true homography. The other views are registered onto the reference
// by refining their corners for best ink correlation. The output keeps only ink present in every view:
// drawing on this wall lines up in all photos; things seen through the glass (other walls, glass edges)
// shift with the camera angle, so they drop out. Output: grey JPEG, white = clear glass, black = ink.
struct View { var ink: [UInt8]; var small: [Float]; var W: Int; var H: Int; var q: [Double] }
func load(_ path: String, _ q: [Double]) -> View {
  let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil)!, 0, nil)!
  let W = im.width, H = im.height
  let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
  let p = c.data!.assumingMemoryBound(to: UInt8.self)
  var ink = [UInt8](repeating: 0, count: W*H)
  for i in 0..<(W*H) {
    let r = Double(p[i*4]), g = Double(p[i*4+1]), b = Double(p[i*4+2])
    let mx = max(r, g, b), mn = min(r, g, b)
    if mx - mn > 38 { ink[i] = 255; continue }            // wood or colour: not glass, mark invalid
    let lum = 0.299*r + 0.587*g + 0.114*b
    ink[i] = UInt8(max(0, min(254, (205 - lum) / 120 * 254))) }
  // quarter-size ink for coarse registration
  let w4 = W/4, h4 = H/4; var small = [Float](repeating: 0, count: w4*h4)
  for y in 0..<h4 { for x in 0..<w4 { var s: Float = 0
    for dy in 0..<4 { for dx in 0..<4 { let v = ink[(y*4+dy)*W + x*4+dx]; s += v == 255 ? 0 : Float(v) } }
    small[y*w4+x] = s/16 } }
  return View(ink: ink, small: small, W: W, H: H, q: q)
}
func homog(_ q: [Double]) -> [Double] {
  let (x0,y0,x1,y1,x2,y2,x3,y3) = (q[0],q[1],q[2],q[3],q[4],q[5],q[6],q[7])
  let dx1 = x1-x2, dx2 = x3-x2, dx3 = x0-x1+x2-x3, dy1 = y1-y2, dy2 = y3-y2, dy3 = y0-y1+y2-y3
  let den = dx1*dy2 - dx2*dy1
  let g = (dx3*dy2 - dx2*dy3)/den, h = (dx1*dy3 - dx3*dy1)/den
  return [x1-x0+g*x1, x3-x0+h*x3, x0, y1-y0+g*y1, y3-y0+h*y3, y0, g, h]
}
@inline(__always) func map(_ H: [Double], _ u: Double, _ v: Double) -> (Double, Double) {
  let w = H[6]*u + H[7]*v + 1; return ((H[0]*u + H[1]*v + H[2])/w, (H[3]*u + H[4]*v + H[5])/w) }
// sample ink: returns -1 if invalid (wood / outside)
@inline(__always) func sampleFull(_ V: View, _ x: Double, _ y: Double) -> Double {
  let xi = Int(x), yi = Int(y); if xi < 0 || yi < 0 || xi >= V.W-1 || yi >= V.H-1 { return -1 }
  let fx = x - Double(xi), fy = y - Double(yi); let i = yi*V.W + xi
  let a = V.ink[i], b = V.ink[i+1], c = V.ink[i+V.W], d = V.ink[i+V.W+1]
  if a == 255 || b == 255 || c == 255 || d == 255 { return -1 }
  return (Double(a)*(1-fx) + Double(b)*fx)*(1-fy) + (Double(c)*(1-fx) + Double(d)*fx)*fy }
@inline(__always) func sampleSmall(_ V: View, _ x: Double, _ y: Double) -> Double {
  let w4 = V.W/4, h4 = V.H/4; let X = x/4 - 0.5, Y = y/4 - 0.5
  let xi = Int(X), yi = Int(Y); if xi < 0 || yi < 0 || xi >= w4-1 || yi >= h4-1 { return 0 }
  let fx = X - Double(xi), fy = Y - Double(yi); let i = yi*w4 + xi
  return (Double(V.small[i])*(1-fx) + Double(V.small[i+1])*fx)*(1-fy) + (Double(V.small[i+w4])*(1-fx) + Double(V.small[i+w4+1])*fx)*fy }
func ncc(_ a: [Double], _ b: [Double]) -> Double {
  let n = Double(a.count); let ma = a.reduce(0,+)/n, mb = b.reduce(0,+)/n
  var s = 0.0, sa = 0.0, sb = 0.0
  for i in 0..<a.count { let x = a[i]-ma, y = b[i]-mb; s += x*y; sa += x*x; sb += y*y }
  return s / max(1e-9, (sa*sb).squareRoot()) }

let a = CommandLine.arguments
let out = a[1], S = Int(a[2])!
var views: [View] = []
var k = 3
while k < a.count { let q = (1...8).map { Double(a[k+$0])! }; views.append(load(a[k], q)); print("loaded", a[k]); k += 9 }
let ref = views[0]; let Href = homog(ref.q)
// reference samples on a grid
func grid(_ n: Int, _ small: Bool) -> [Double] {
  var r = [Double](); r.reserveCapacity(n*n)
  for j in 0..<n { for i in 0..<n { let (x, y) = map(Href, (Double(i)+0.5)/Double(n), (Double(j)+0.5)/Double(n))
    r.append(small ? sampleSmall(ref, x, y) : max(0, sampleFull(ref, x, y))) } }
  return r }
for vi in 1..<views.count {
  var q = views[vi].q
  func score(_ q: [Double], _ n: Int, _ small: Bool, _ R: [Double]) -> Double {
    let H = homog(q); var b = [Double](); b.reserveCapacity(n*n)
    for j in 0..<n { for i in 0..<n { let (x, y) = map(H, (Double(i)+0.5)/Double(n), (Double(j)+0.5)/Double(n))
      b.append(small ? sampleSmall(views[vi], x, y) : max(0, sampleFull(views[vi], x, y))) } }
    return ncc(R, b) }
  for (n, small, steps) in [(160, true, [64.0, 32, 16]), (360, true, [8.0, 4]), (900, false, [3.0, 1.5, 0.75])] {
    let R = grid(n, small); var best = score(q, n, small, R)
    for st in steps { var improved = true; var rounds = 0
      while improved && rounds < 12 { improved = false; rounds += 1
        // move all corners together first (translation), then each corner
        for (dx, dy) in [(st,0.0),(-st,0),(0,st),(0,-st)] {
          var t = q; for c in 0..<4 { t[c*2] += dx; t[c*2+1] += dy }
          let s = score(t, n, small, R); if s > best { best = s; q = t; improved = true } }
        for c in 0..<8 { for d in [st, -st] { var t = q; t[c] += d
          let s = score(t, n, small, R); if s > best { best = s; q = t; improved = true } } } } }
    print("view", vi, "level", n, "ncc", String(format: "%.3f", best)) }
  views[vi].q = q
  print("refined corners", q.map { Int($0.rounded()) })
}
// final: keep ink present in every view (others dilated by 1 px to forgive tiny misregistration)
let Hs = views.map { homog($0.q) }
var res = [UInt8](repeating: 255, count: S*S)
var others = [[Double]](repeating: [Double](repeating: -1, count: S*S), count: views.count)
for vi in 0..<views.count { for j in 0..<S { for i in 0..<S {
  let (x, y) = map(Hs[vi], (Double(i)+0.5)/Double(S), (Double(j)+0.5)/Double(S))
  others[vi][j*S+i] = sampleFull(views[vi], x, y) } } }
for j in 0..<S { for i in 0..<S {
  var v = others[0][j*S+i]; if v < 0 { v = 0 }
  for vi in 1..<views.count {
    var m = -1.0, anyValid = false
    for dy in -1...1 { for dx in -1...1 { let x = i+dx, y = j+dy
      if x < 0 || y < 0 || x >= S || y >= S { continue }
      let o = others[vi][y*S+x]; if o >= 0 { anyValid = true; m = max(m, o) } } }
    if anyValid { v = min(v, m) } }   // where a view is blocked (post, edge of frame) it has no say
  res[j*S+i] = UInt8(255 - max(0, min(254, v))) } }
let g = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: S, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
let gp = g.data!.assumingMemoryBound(to: UInt8.self); for i in 0..<(S*S) { gp[i] = res[i] }
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, g.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); CGImageDestinationFinalize(d)
print("done", out)
