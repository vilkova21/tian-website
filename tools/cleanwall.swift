import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// cleanwall in.png out.png [rect:x0,y0,x1,y1 ...] [seg:x0,y0,x1,y1 ...]
// Keeps ink only inside the given rectangles (the wall's own panels), then removes long straight
// slanted lines (glass edges and far panels seen through the glass), plus any segments given by hand.
// Removed bands are filled from the ink on either side, so strokes that cross them stay joined.
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let W = im.width, H = im.height
let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
c.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
let p = c.data!.assumingMemoryBound(to: UInt8.self)
@inline(__always) func al(_ x: Int, _ y: Int) -> Int { Int(p[(y*W+x)*4+3]) }
func setA(_ x: Int, _ y: Int, _ v: Int) { let k = (y*W+x)*4; let g = UInt8(v * 28 / 255); p[k] = g; p[k+1] = g; p[k+2] = g; p[k+3] = UInt8(v) }
let rects = a.dropFirst(3).filter { $0.hasPrefix("rect:") }.map { $0.dropFirst(5).split(separator: ",").map { Int($0)! } }
let segs = a.dropFirst(3).filter { $0.hasPrefix("seg:") }.map { $0.dropFirst(4).split(separator: ",").map { Double($0)! } }
if !rects.isEmpty { for y in 0..<H { for x in 0..<W where !rects.contains(where: { x >= $0[0] && x <= $0[2] && y >= $0[1] && y <= $0[3] }) { setA(x, y, 0) } } }
var erase = [Bool](repeating: false, count: W*H)
var normals: [(Double, Double)] = []
var nrm = [Int](repeating: -1, count: W*H)
func band(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ half: Double) {
  let L = ((x1-x0)*(x1-x0) + (y1-y0)*(y1-y0)).squareRoot(); let ux = (x1-x0)/L, uy = (y1-y0)/L; let nx = -uy, ny = ux
  let id = normals.count; normals.append((nx, ny))
  for s in stride(from: 0.0, through: L, by: 0.5) { for o in stride(from: -half, through: half, by: 0.5) {
    let x = Int((x0 + ux*s + nx*o).rounded()), y = Int((y0 + uy*s + ny*o).rounded())
    if x >= 0 && y >= 0 && x < W && y < H { erase[y*W+x] = true; nrm[y*W+x] = id } } } }
// Hough for slanted lines (10–80° off the axes)
let angs = stride(from: -89.5, through: 89.5, by: 0.5).filter { abs($0) > 10 && abs(abs($0) - 90) > 10 }
let D = Int((Double(W*W + H*H)).squareRoot()) + 1, R = 2*D+1
var acc = [Int](repeating: 0, count: angs.count * R)
let cs = angs.map { cos($0 * .pi / 180) }, sn = angs.map { sin($0 * .pi / 180) }
for y in 0..<H { for x in 0..<W where al(x, y) > 115 {
  for t in 0..<angs.count { acc[t*R + Int((Double(x)*cs[t] + Double(y)*sn[t]).rounded()) + D] += 1 } } }
for _ in 0..<40 {
  var best = 0, bi = 0
  for i in 0..<acc.count where acc[i] > best { best = acc[i]; bi = i }
  if best < 200 { break }
  let t = bi / R, r = Double(bi % R - D)
  for dt in -6...6 { let tt = t + dt; if tt < 0 || tt >= angs.count { continue }
    for dr in -12...12 { let rr = bi % R + dr; if rr >= 0 && rr < R { acc[tt*R + rr] = 0 } } }
  let ct = cs[t], st = sn[t]
  var pts: [(Double, Double, Bool)] = []
  for s in stride(from: -Double(D), through: Double(D), by: 1) {
    let x = r*ct - s*st, y = r*st + s*ct
    if x < 0 || y < 0 || x >= Double(W) || y >= Double(H) { continue }
    var hit = false
    for o in -2...2 { let xx = Int((x + Double(o)*ct).rounded()), yy = Int((y + Double(o)*st).rounded())
      if xx >= 0 && yy >= 0 && xx < W && yy < H && al(xx, yy) > 115 { hit = true } }
    pts.append((x, y, hit)) }
  var i = 0
  while i < pts.count {
    if !pts[i].2 { i += 1; continue }
    var j = i, gap = 0, last = i
    while j < pts.count && gap <= 12 { if pts[j].2 { gap = 0; last = j } else { gap += 1 }; j += 1 }
    if last - i > (ProcessInfo.processInfo.environment["MINLEN"].flatMap { Int($0) } ?? 140) { band(pts[i].0, pts[i].1, pts[last].0, pts[last].1, 5.5); print("line", angs[t], "len", last - i) }
    i = j }
}
for s in segs { band(s[0], s[1], s[2], s[3], 6.5) }
// inpaint: each erased pixel takes the lighter of the first un-erased pixels on either side, along the band's normal
var out = [Int](repeating: 0, count: W*H)
for y in 0..<H { for x in 0..<W where erase[y*W+x] {
  let (nx, ny) = normals[nrm[y*W+x]]
  var vs = [0, 0]
  for (k, sgn) in [-1.0, 1.0].enumerated() {
    for d in stride(from: 1.0, through: 24, by: 1) { let xx = Int((Double(x) + sgn*nx*d).rounded()), yy = Int((Double(y) + sgn*ny*d).rounded())
      if xx < 0 || yy < 0 || xx >= W || yy >= H { break }
      if !erase[yy*W+xx] { vs[k] = al(xx, yy); break } } }
  out[y*W+x] = min(vs[0], vs[1]) } }
// clone-fill: each erased pixel copies the ink one band-width further along the band's normal,
// so the writing on either side carries on through the gap instead of leaving a clear stripe
var src = [Int](repeating: 0, count: W*H); for i in 0..<(W*H) { src[i] = Int(p[i*4+3]) }
for y in 0..<H { for x in 0..<W where erase[y*W+x] {
  let (nx, ny) = normals[nrm[y*W+x]]
  var v = 0, found = false
  for off in [15.0, -15.0, 22.0, -22.0, 30.0, -30.0] {
    let xx = Int((Double(x) + nx*off).rounded()), yy = Int((Double(y) + ny*off).rounded())
    if xx >= 0 && yy >= 0 && xx < W && yy < H && !erase[yy*W+xx] { v = src[yy*W+xx]; found = true; break } }
  out[y*W+x] = found ? v : 0 } }
for i in 0..<(W*H) where erase[i] { setA(i % W, i / W, out[i]) }
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, c.makeImage()!, nil); CGImageDestinationFinalize(d)
