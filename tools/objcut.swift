// usage: objcut <src.jpg> <out-base> <probeX 0..1> <probeY 0..1> [maxSide]
// Vision foreground instance under the probe point -> cropped colour JPG + alpha-only PNG mask (out-base.jpg, out-base-mask.png)
import Foundation
import Vision
import CoreImage
import ImageIO
import UniformTypeIdentifiers
import CoreGraphics

let a = CommandLine.arguments
let src = URL(fileURLWithPath: a[1]); let outBase = a[2]
let px = Double(a[3])!, py = Double(a[4])!
let maxSide = a.count > 5 ? Int(a[5])! : 1600
let isrc = CGImageSourceCreateWithURL(src as CFURL, nil)!
let img = CGImageSourceCreateThumbnailAtIndex(isrc, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 4096] as CFDictionary)!
let W = img.width, H = img.height
let req = VNGenerateForegroundInstanceMaskRequest()
let handler = VNImageRequestHandler(cgImage: img, options: [:])
try handler.perform([req])
let obs = req.results!.first!
let lab = obs.instanceMask
CVPixelBufferLockBaseAddress(lab, .readOnly)
let lw = CVPixelBufferGetWidth(lab), lh = CVPixelBufferGetHeight(lab), lrow = CVPixelBufferGetBytesPerRow(lab)
let lp = CVPixelBufferGetBaseAddress(lab)!.assumingMemoryBound(to: UInt8.self)
var counts = [Int](repeating: 0, count: 256)
let cx = Int(px * Double(lw)), cy = Int(py * Double(lh))
for y in max(0, cy - 6)..<min(lh, cy + 6) { for x in max(0, cx - 6)..<min(lw, cx + 6) { counts[Int(lp[y * lrow + x])] += 1 } }
counts[0] = 0
let best = counts.enumerated().max(by: { $0.element < $1.element })!.offset
CVPixelBufferUnlockBaseAddress(lab, .readOnly)
print("instances", obs.allInstances.count, "picked", best)
let mbuf = try obs.generateScaledMaskForImage(forInstances: IndexSet(integer: best), from: handler)
CVPixelBufferLockBaseAddress(mbuf, .readOnly)
let mw = CVPixelBufferGetWidth(mbuf), mh = CVPixelBufferGetHeight(mbuf), mrow = CVPixelBufferGetBytesPerRow(mbuf)
let mp = CVPixelBufferGetBaseAddress(mbuf)!
var alpha = [UInt8](repeating: 0, count: mw * mh)
var x0 = mw, x1 = 0, y0 = mh, y1 = 0
for y in 0..<mh { let row = (mp + y * mrow).assumingMemoryBound(to: Float32.self)
  for x in 0..<mw { let v = max(0, min(1, (row[x] - 0.2) / 0.6)); let q = UInt8(v * 255); alpha[y * mw + x] = q
    if q > 30 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } } }
CVPixelBufferUnlockBaseAddress(mbuf, .readOnly)
// keep only the connected component under the probe (drops stray bits of plinth etc.)
do {
  var keep = [Bool](repeating: false, count: mw * mh)
  var sx = Int(px * Double(mw)), sy = Int(py * Double(mh))
  if alpha[sy * mw + sx] < 128 { // search nearby
    outer: for r in 1..<200 { for dy in -r...r { for dx in [-r, r] { let xx = sx + dx, yy = sy + dy
      if xx >= 0 && yy >= 0 && xx < mw && yy < mh && alpha[yy * mw + xx] >= 128 { sx = xx; sy = yy; break outer } } } }
  }
  var stack = [sy * mw + sx]; keep[sy * mw + sx] = true
  while let i = stack.popLast() { let x = i % mw, y = i / mw
    for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let xx = x + dx, yy = y + dy
      if xx < 0 || yy < 0 || xx >= mw || yy >= mh { continue }
      let j = yy * mw + xx; if !keep[j] && alpha[j] > 10 { keep[j] = true; stack.append(j) } } }
  x0 = mw; x1 = 0; y0 = mh; y1 = 0
  for i in 0..<(mw * mh) { if !keep[i] { alpha[i] = 0 } else if alpha[i] > 30 { let x = i % mw, y = i / mw; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
}
// optional: eat the cast shadow on the white plinth - cool, unsaturated pixels reached from outside the piece
if CommandLine.arguments.count > 8 && CommandLine.arguments[8] == "shadow" {
  let W = mw, H = mh; print("mask", mw, mh, "img", img.width, img.height)
  let cs0 = CGColorSpace(name: CGColorSpace.sRGB)!
  let rc = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs0, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  rc.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
  let pp = rc.data!.assumingMemoryBound(to: UInt8.self)   // row 0 = top
  func shadowLike(_ i: Int) -> Bool {
    let r = Int(pp[i*4]), g = Int(pp[i*4+1]), b = Int(pp[i*4+2])
    let mx = max(r, g, b), mn = min(r, g, b); let lum = (r * 3 + g * 6 + b) / 10
    return lum > 95 && mx - mn < 26 && b >= r - 6
  }
  var seen = [Bool](repeating: false, count: W * H)
  var st: [Int] = []
  for i in 0..<(W * H) where alpha[i] < 60 {
    let x = i % W, y = i / W
    for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let xx = x + dx, yy = y + dy
      if xx >= 0 && yy >= 0 && xx < W && yy < H { let j = yy * W + xx; if alpha[j] >= 60 && !seen[j] && shadowLike(j) { seen[j] = true; st.append(j) } } }
  }
  var eaten = 0
  while let i = st.popLast() { alpha[i] = 0; eaten += 1; let x = i % W, y = i / W
    for (dx, dy) in [(1,0),(-1,0),(0,1),(0,-1)] { let xx = x + dx, yy = y + dy
      if xx >= 0 && yy >= 0 && xx < W && yy < H { let j = yy * W + xx; if alpha[j] >= 60 && !seen[j] && shadowLike(j) { seen[j] = true; st.append(j) } } } }
  print("shadow eaten", eaten)
}
// optional bottom trim: "trim:<px>:<fx0>:<fx1>" lifts the bottom edge by px between those fractions of the width
for arg in CommandLine.arguments where arg.hasPrefix("trim:") {
  let f = arg.split(separator: ":"); let d = Int(f[1])!, a0 = Double(f[2])!, a1 = Double(f[3])!
  let xa = x0 + Int(Double(x1 - x0) * a0), xb = x0 + Int(Double(x1 - x0) * a1)
  for x in xa...xb {
    var y = y1; while y > y0 && alpha[y * mw + x] < 128 { y -= 1 }   // lowest solid pixel in this column
    // taper the lift at both ends of the range so the new edge joins smoothly
    let t = Double(x - xa) / Double(max(1, xb - xa)); let w = sin(t * Double.pi)
    let lift = Int(Double(d) * min(1, w * 1.6))
    for yy in max(y0, y - lift)...y { alpha[yy * mw + x] = 0 }
  }
}
// crisp edge: erode a little (drops the halo of plinth/wall), smooth the stair-steps, then a hard threshold
do {
  let erode = Double(CommandLine.arguments.count > 6 ? CommandLine.arguments[6] : "4")!
  let gray = CGColorSpaceCreateDeviceGray()
  let prov = CGDataProvider(data: Data(alpha) as CFData)!
  let gimg = CGImage(width: mw, height: mh, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: mw, space: gray, bitmapInfo: CGBitmapInfo(rawValue: 0), provider: prov, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
  var ci = CIImage(cgImage: gimg)
  let ext = ci.extent
  ci = ci.clampedToExtent()
  for arg in CommandLine.arguments where arg.hasPrefix("close:") {   // fill notches: grow then shrink by the same amount
    let r = Double(arg.dropFirst(6))!
    ci = ci.applyingFilter("CIMorphologyMaximum", parameters: ["inputRadius": r]).applyingFilter("CIMorphologyMinimum", parameters: ["inputRadius": r])
  }
  ci = ci.applyingFilter("CIMorphologyMinimum", parameters: ["inputRadius": erode])
  ci = ci.applyingFilter("CIGaussianBlur", parameters: ["inputRadius": Double(CommandLine.arguments.count > 7 ? CommandLine.arguments[7] : "10")!]).cropped(to: ext)
  let ctxCI = CIContext(options: [.workingColorSpace: NSNull()])
  var out = [UInt8](repeating: 0, count: mw * mh)
  ctxCI.render(ci, toBitmap: &out, rowBytes: mw, bounds: ext, format: .L8, colorSpace: nil)
  for i in 0..<(mw * mh) { let v = (Double(out[i]) - 115) / 25; alpha[i] = UInt8(max(0, min(1, v)) * 255) }
  x0 = mw; x1 = 0; y0 = mh; y1 = 0
  for i in 0..<(mw * mh) where alpha[i] > 30 { let x = i % mw, y = i / mw; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) }
}
let pad = 6
x0 = max(0, x0 - pad); y0 = max(0, y0 - pad); x1 = min(mw - 1, x1 + pad); y1 = min(mh - 1, y1 + pad)
let cw = x1 - x0 + 1, ch = y1 - y0 + 1
let s = min(1.0, Double(maxSide) / Double(max(cw, ch)))
let ow = Int(Double(cw) * s), oh = Int(Double(ch) * s)
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
// colour: crop, scale
let crop = img.cropping(to: CGRect(x: x0, y: y0, width: cw, height: ch))!
let cctx = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
cctx.interpolationQuality = .high
cctx.draw(crop, in: CGRect(x: 0, y: 0, width: ow, height: oh))
// mask: alpha-only image in RGBA (black, alpha = mask)
var mdata = [UInt8](repeating: 0, count: cw * ch * 4)
for y in 0..<ch { for x in 0..<cw { mdata[(y * cw + x) * 4 + 3] = alpha[(y + y0) * mw + (x + x0)] } }
let mprov = CGDataProvider(data: Data(mdata) as CFData)!
let mimg = CGImage(width: cw, height: ch, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: cw * 4, space: cs, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: mprov, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
let mctx = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
mctx.interpolationQuality = .high
mctx.draw(mimg, in: CGRect(x: 0, y: 0, width: ow, height: oh))
// preview: colour over paper
let pctx = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: ow * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
pctx.setFillColor(CGColor(red: 0.93, green: 0.90, blue: 0.86, alpha: 1)); pctx.fill(CGRect(x: 0, y: 0, width: ow, height: oh))
pctx.saveGState(); pctx.clip(to: CGRect(x: 0, y: 0, width: ow, height: oh), mask: mctx.makeImage()!)
pctx.draw(cctx.makeImage()!, in: CGRect(x: 0, y: 0, width: ow, height: oh)); pctx.restoreGState()
func write(_ i: CGImage, _ p: String, _ t: UTType) { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: p) as CFURL, t.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(d, i, [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary); CGImageDestinationFinalize(d) }
write(cctx.makeImage()!, outBase + ".jpg", .jpeg)
write(mctx.makeImage()!, outBase + "-mask.png", .png)
write(pctx.makeImage()!, outBase + "-preview.jpg", .jpeg)
print("out", ow, oh)
