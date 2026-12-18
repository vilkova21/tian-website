import Foundation; import CoreGraphics; import ImageIO; import UniformTypeIdentifiers; import Vision
// usage: paintcut2 in.jpg out.png preview.jpg [tol]
// 1. Vision foreground mask (instance under the centre) gives a rough cut.
// 2. The mount colour is sampled just outside that cut; anything still kept that matches it
//    and is connected to the outside is grown away (the mount chunks), stopping at the paper edge.
// 3. Keep the largest piece, fill its holes, soften the edge by a pixel, crop.
let a = CommandLine.arguments
let tol = a.count > 4 ? Double(a[4])! : 20
let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: a[1]) as CFURL, nil)!
let im = CGImageSourceCreateImageAtIndex(src, 0, nil)!
let W = im.width, H = im.height, N = W*H
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W*4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(im, in: CGRect(x: 0, y: 0, width: W, height: H))
let px = ctx.data!.assumingMemoryBound(to: UInt8.self)
// CGContext rows are top-down in memory for this setup
let req = VNGenerateForegroundInstanceMaskRequest()
let h = VNImageRequestHandler(cgImage: im)
try h.perform([req])
let r = req.results!.first!
let mbuf = try r.generateScaledMaskForImage(forInstances: r.allInstances, from: h)
CVPixelBufferLockBaseAddress(mbuf, .readOnly)
let mbr = CVPixelBufferGetBytesPerRow(mbuf)/4; let mp = CVPixelBufferGetBaseAddress(mbuf)!.assumingMemoryBound(to: Float32.self)
var keep = [Bool](repeating: false, count: N)
for y in 0..<H { for x in 0..<W { keep[y*W+x] = mp[y*mbr+x] > 0.5 } }
CVPixelBufferUnlockBaseAddress(mbuf, .readOnly)
@inline(__always) func rgb(_ i: Int) -> (Double, Double, Double) { (Double(px[i*4]), Double(px[i*4+1]), Double(px[i*4+2])) }
// sample the mount: pixels outside the mask within 12 px of it, not saturated (skip wood), not dark
var samples: [(Double, Double, Double)] = []
var dist = [Int](repeating: 9999, count: N)
var q: [Int] = []; q.reserveCapacity(N)
for i in 0..<N where keep[i] { dist[i] = 0; q.append(i) }
var head = 0
while head < q.count { let i = q[head]; head += 1; let d = dist[i]; if d >= 12 { continue }
  let x = i % W, y = i / W
  for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let nx = x+dx, ny = y+dy; if nx < 0 || ny < 0 || nx >= W || ny >= H { continue }
    let j = ny*W+nx; if dist[j] > d+1 { dist[j] = d+1; q.append(j) } } }
for i in 0..<N where dist[i] >= 4 && dist[i] <= 12 {
  let (R, G, B) = rgb(i); let mx = max(R, G, B), mn = min(R, G, B)
  if mx - mn < 40 && mx > 120 { samples.append((R, G, B)) } }
func med(_ v: [Double]) -> Double { let s = v.sorted(); return s.isEmpty ? 0 : s[s.count/2] }
let mR = med(samples.map{$0.0}), mG = med(samples.map{$0.1}), mB = med(samples.map{$0.2})
print("mount", Int(mR), Int(mG), Int(mB), "samples", samples.count)
// chroma-weighted distance, so shading on the mount still counts as mount
@inline(__always) func mountish(_ i: Int) -> Bool {
  let (R, G, B) = rgb(i)
  let L = (R + G + B) / 3, mL = (mR + mG + mB) / 3
  let cr = (R - L) - (mR - mL), cg = (G - L) - (mG - mL), cb = (B - L) - (mB - mL)
  let chroma = (cr*cr + cg*cg + cb*cb).squareRoot()
  return chroma * 1.6 + abs(L - mL) * 0.45 < tol
}
// grow the outside into kept pixels that look like mount
var outside = [Bool](repeating: false, count: N)
q.removeAll(keepingCapacity: true); head = 0
for i in 0..<N where !keep[i] { outside[i] = true; q.append(i) }
while head < q.count { let i = q[head]; head += 1; let x = i % W, y = i / W
  for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let nx = x+dx, ny = y+dy; if nx < 0 || ny < 0 || nx >= W || ny >= H { continue }
    let j = ny*W+nx; if !outside[j] && mountish(j) { outside[j] = true; q.append(j) } } }
// open (erode then dilate by 2) to drop thin bridges, then keep the biggest component and fill holes
var inside = outside.map { !$0 }
func erode(_ m: [Bool], _ k: Int) -> [Bool] { var o = m
  for y in 0..<H { for x in 0..<W where m[y*W+x] { var ok = true
    outer: for dy in -k...k { for dx in -k...k { let nx = x+dx, ny = y+dy
      if nx < 0 || ny < 0 || nx >= W || ny >= H || !m[ny*W+nx] { ok = false; break outer } } }
    o[y*W+x] = ok } }; return o }
func dilate(_ m: [Bool], _ k: Int) -> [Bool] { var o = m
  for y in 0..<H { for x in 0..<W where !m[y*W+x] {
    outer: for dy in -k...k { for dx in -k...k { let nx = x+dx, ny = y+dy
      if nx >= 0 && ny >= 0 && nx < W && ny < H && m[ny*W+nx] { o[y*W+x] = true; break outer } } } } }; return o }
inside = dilate(erode(inside, 3), 3)
var comp = [Int](repeating: -1, count: N); var best = -1, bestN = 0, cid = 0
for s in 0..<N where inside[s] && comp[s] < 0 {
  q.removeAll(keepingCapacity: true); q.append(s); comp[s] = cid; head = 0
  while head < q.count { let i = q[head]; head += 1; let x = i % W, y = i / W
    for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let nx = x+dx, ny = y+dy; if nx < 0 || ny < 0 || nx >= W || ny >= H { continue }
      let j = ny*W+nx; if inside[j] && comp[j] < 0 { comp[j] = cid; q.append(j) } } }
  if q.count > bestN { bestN = q.count; best = cid }; cid += 1 }
var paper = comp.map { $0 == best }
// fill holes: background reachable from the border stays background
var bg = [Bool](repeating: false, count: N); q.removeAll(keepingCapacity: true); head = 0
for x in 0..<W { for y in [0, H-1] { let i = y*W+x; if !paper[i] { bg[i] = true; q.append(i) } } }
for y in 0..<H { for x in [0, W-1] { let i = y*W+x; if !paper[i] && !bg[i] { bg[i] = true; q.append(i) } } }
while head < q.count { let i = q[head]; head += 1; let x = i % W, y = i / W
  for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let nx = x+dx, ny = y+dy; if nx < 0 || ny < 0 || nx >= W || ny >= H { continue }
    let j = ny*W+nx; if !paper[j] && !bg[j] { bg[j] = true; q.append(j) } } }
paper = bg.map { !$0 }
// soft 1px edge
var minX = W, minY = H, maxX = 0, maxY = 0
for y in 0..<H { for x in 0..<W { let i = y*W+x
  var s = 0, n = 0
  for dy in -1...1 { for dx in -1...1 { let nx = x+dx, ny = y+dy; if nx >= 0 && ny >= 0 && nx < W && ny < H { n += 1; if paper[ny*W+nx] { s += 1 } } } }
  let m = Double(s) / Double(n)
  for c in 0..<4 { px[i*4+c] = UInt8(Double(px[i*4+c]) * m) }
  if m > 0.5 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) } } }
let full = ctx.makeImage()!
let crop = full.cropping(to: CGRect(x: minX, y: minY, width: maxX-minX+1, height: maxY-minY+1))!
let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d, crop, nil); CGImageDestinationFinalize(d)
let s = 500.0 / Double(max(crop.width, crop.height)); let pw = Int(Double(crop.width)*s)+20, ph = Int(Double(crop.height)*s)+20
let pc = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
pc.setFillColor(CGColor(red: 0.5, green: 0.1, blue: 0.1, alpha: 1)); pc.fill(CGRect(x: 0, y: 0, width: pw, height: ph))
pc.draw(crop, in: CGRect(x: 10, y: 10, width: Double(crop.width)*s, height: Double(crop.height)*s))
let d2 = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[3]) as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(d2, pc.makeImage()!, nil); CGImageDestinationFinalize(d2)
print("crop", crop.width, crop.height)
