import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers
// roundfeet3 in.jpg out.jpg [fixR:cx:r:vis ...]  colour left half, mask right half.
// Finds the feet under the dish and redraws each one, below where it meets the dish, as the lower part of a circle
// as wide as the foot's widest row. "fix" args give the size to use for a foot the cut-out got wrong.
let a = CommandLine.arguments
let im = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!, 0, nil)!
let FW = im.width, H = im.height, W = FW/2
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let c = CGContext(data: nil, width: FW, height: H, bitsPerComponent: 8, bytesPerRow: FW*4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.draw(im, in: CGRect(x: 0, y: 0, width: FW, height: H))
let p = c.data!.assumingMemoryBound(to: UInt8.self)
func m(_ x: Int, _ y: Int) -> Int { Int(p[(y*FW + W + x)*4]) }
func setm(_ x: Int, _ y: Int, _ v: UInt8) { let i = (y*FW + W + x)*4; p[i] = v; p[i+1] = v; p[i+2] = v }
func lum(_ x: Int, _ y: Int) -> Int { let i = (y*FW + x)*4; return (Int(p[i])*3 + Int(p[i+1])*6 + Int(p[i+2]))/10 }
if let sp = ProcessInfo.processInfo.environment["STRIP"] { let v = sp.split(separator: ",").map { Int($0)! }  // x0,x1,maxpx
  for x in v[0]...v[1] { var y = H - 1; while y > 0 && m(x, y) < 40 { setm(x, y, 0); y -= 1 }; var k = 0
    while k < v[2] && y > 0 && m(x, y) >= 40 && ((lum(x, y) < 100 && Int(p[(y*FW + x)*4]) > Int(p[(y*FW + x)*4 + 2]) + 12) || m(x, y) < 220) { setm(x, y, 0); y -= 1; k += 1 } } }
var cov = [Int](repeating: 0, count: H)
for y in 0..<H { var n = 0; for x in 0..<W where m(x,y) > 128 { n += 1 }; cov[y] = n }
let ymax = cov.indices.max(by: { cov[$0] < cov[$1] })!
var yt = -1; for y in ymax..<H where cov[y] < cov[ymax] / 5 { yt = y; break }
var log: [String] = []
if yt >= 0 {
  let yr = min(H-1, yt + 4)
  var segs: [(Int, Int)] = []; var s = -1
  for x in 0...W { let on = x < W && m(x, yr) > 128
    if on && s < 0 { s = x }; if !on && s >= 0 { if x - s > 6 { segs.append((s, x-1)) }; s = -1 } }
  let fixes = a.dropFirst(3).map { $0.split(separator: ":").map { Double($0)! } }   // cx, r, vis
  for (x0, x1) in segs {
    let c0 = Double(x0 + x1) / 2; let w0 = x1 - x0 + 1
    func run(_ y: Int, _ x: Int) -> (Int, Int) { if m(x, y) < 128 { return (x, x - 1) }; var a = x, b = x; while a > 0 && m(a-1, y) >= 128 { a -= 1 }; while b < W-1 && m(b+1, y) >= 128 { b += 1 }; return (a, b) }
    var bottom = yt; for x in x0...x1 { var y = H-1; while y > yt && m(x, y) < 128 { y -= 1 }; bottom = max(bottom, y) }
    var bottom2 = yt; for x in Int(c0) - w0/6...Int(c0) + w0/6 { var y = H-1; while y > yt && m(x, y) < 128 { y -= 1 }; bottom2 = max(bottom2, y) }
    bottom = bottom2
    // go up from just under the dish until the foot starts to flare into the dish: that row is the junction,
    // and the width there is the ball's diameter
    var y = yt + 4; var wPrev = w0
    while y > 1 { let (ra, rb) = run(y - 1, Int(c0)); let w = rb - ra + 1; if Double(w) > Double(wPrev) * 1.08 + 2 { break }; wPrev = max(wPrev, w); y -= 1 }
    let yj = y
    let (ja, jb) = run(yj, Int(c0))
    var cx = Double(ja + jb + 1) / 2, r = Double(jb - ja + 1) / 2
    var vis = Double(bottom - yj)
    var tag = ""
    if let fr = ProcessInfo.processInfo.environment["FIXR"] { let v = fr.split(separator: ",").map { Double($0)! }; r = cx < Double(W) / 2.5 ? v[0] : v[1]; tag = " (r set)" }
    for f in fixes where abs(f[0] - cx) < 60 { cx = f[0]; r = f[1]; vis = f[2]; tag = " (fixed)" }
    if vis < 3 { continue }
    let cy = vis < r ? Double(yj) : Double(yj) + vis - r   // a shallow foot becomes a full half ball
    let xa = max(0, Int(cx - r) - 40), xb = min(W - 1, Int(cx + r) + 40)
    var oldm = [Int](repeating: 0, count: (xb - xa + 1) * H); for yy in 0..<H { for x in xa...xb { oldm[yy * (xb - xa + 1) + x - xa] = m(x, yy) } }
    for yy in yj..<H { for x in xa...xb {
      let dy = max(0, Double(yy) + 0.5 - cy)   // above the centre the foot keeps its full width up to the dish
      let d = sqrt(pow(Double(x) + 0.5 - cx, 2) + dy * dy)
      let v = max(0, min(1, r - d + 0.5))
      setm(x, yy, UInt8((yy < yj + 2 ? max(Double(m(x, yy)) / 255, v) : v) * 255)) } }
    // colour for pixels the old cut-out did not cover: the average colour of the real foot in that row (or overall)
    var tot = [0.0, 0.0, 0.0], tn = 0.0
    var rowAvg = [[Double]?](repeating: nil, count: H)
    for yy in yj..<H { var acc = [0.0, 0.0, 0.0], n = 0.0
      for x in xa...xb where oldm[yy * (xb - xa + 1) + x - xa] >= 200 { for ch in 0..<3 { acc[ch] += Double(p[(yy*FW + x)*4 + ch]) }; n += 1 }
      if n > 3 { let av = acc.map { $0 / n }; if av[0] * 0.3 + av[1] * 0.6 + av[2] * 0.1 < 95 { rowAvg[yy] = av; for ch in 0..<3 { tot[ch] += acc[ch] }; tn += n } } }
    let g = tn > 0 ? tot.map { $0 / tn } : [80, 60, 45]
    var last = g
    for yy in yj..<H { if let ra = rowAvg[yy] { last = ra }
      for x in xa...xb { let i = yy * (xb - xa + 1) + x - xa
        if m(x, yy) > 0 && (oldm[i] < 160 || ProcessInfo.processInfo.environment["FLAT"] != nil) { for ch in 0..<3 { p[(yy*FW + x)*4 + ch] = UInt8(last[ch]) } } } }
    log.append("foot cx\(Int(cx)) r\(Int(r)) vis\(Int(vis)) yj\(yj)\(tag)")
  }
}
print((a[1] as NSString).lastPathComponent, log.joined(separator: "; "))
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, c.makeImage()!, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary); CGImageDestinationFinalize(d)
