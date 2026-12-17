import CoreImage
import Foundation

func residual(_ src: CIImage, context: CIContext) -> [Int] {
    let rect = src.extent
    precondition(!rect.isEmpty && !rect.isInfinite && rect == rect.integral)
    let w = Int(rect.width), h = Int(rect.height)
    let gray = CGColorSpaceCreateDeviceGray()

    func samples(radius: Double) -> [UInt8] {
        let blur = src.clampedToExtent()
            .applyingFilter("CIGaussianBlur", parameters: ["inputRadius": radius])
            .cropped(to: rect)
        var bytes = [UInt8](repeating: 0, count: w * h)
        bytes.withUnsafeMutableBytes { buffer in
            context.render(blur, toBitmap: buffer.baseAddress!, rowBytes: w,
                           bounds: rect, format: .L8, colorSpace: gray)
        }
        return bytes
    }
    let fine = samples(radius: 1)
    let background = samples(radius: 7)
    return zip(background, fine).map { max(0, Int($0.0) - Int($0.1)) }
}
// ---
// A 3 x 3 square, with background outside the image.
func clean(_ mask: [Bool], width w: Int) -> [Bool] {
    precondition(w > 0 && mask.count.isMultiple(of: w))
    let h = mask.count / w
    func pass(_ input: [Bool], erode: Bool) -> [Bool] {
        input.indices.map { p in
            let x = p % w, y = p / w
            var count = 0
            for j in max(0, y - 1)...min(h - 1, y + 1) {
                for i in max(0, x - 1)...min(w - 1, x + 1) {
                    if input[j * w + i] { count += 1 }
                }
            }
            return erode ? count == 9 : count > 0
        }
    }
    let opened = pass(pass(mask, erode: true), erode: false)
    return pass(pass(opened, erode: false), erode: true)
}
// ---
func components(_ mask: [Bool], width w: Int) -> [CGRect] {
    precondition(w > 0 && mask.count.isMultiple(of: w))
    let h = mask.count / w
    var left = mask
    var boxes: [CGRect] = []
    for start in left.indices where left[start] {
        var stack = [start]
        left[start] = false
        var rect = CGRect.null
        while let p = stack.popLast() {
            let x = p % w, y = p / w
            rect = rect.union(CGRect(x: x, y: y, width: 1, height: 1))
            for j in max(0, y - 1)...min(h - 1, y + 1) {
                for i in max(0, x - 1)...min(w - 1, x + 1) {
                    let q = j * w + i
                    if left[q] {
                        left[q] = false
                        stack.append(q)
                    }
                }
            }
        }
        boxes.append(rect)
    }
    return boxes
}
// ---
let paper = CIImage(color: .white)
let stroke = CIImage(color: .black)
    .cropped(to: CGRect(x: 30, y: 8, width: 4, height: 16))
let sample = stroke.composited(over: paper)
    .cropped(to: CGRect(x: 0, y: 0, width: 64, height: 32))
let delta = residual(sample, context: CIContext())
precondition(delta[16 * 64 + 32] > delta[16 * 64 + 2])
let peak = delta.max()!
var ink = delta.map { $0 > peak / 2 }
ink[4 * 64 + 4] = true  // one isolated speck
let regions = components(clean(ink, width: 64), width: 64)
precondition(regions.count == 1 && regions[0].contains(CGPoint(x: 32, y: 16)))

// A separate, hand-drawn mask in top-to-bottom row order.
let rows = ["#...", ".#.#", "...#"]
let mask = rows.joined().map { $0 == "#" }
let boxes = components(mask, width: 4)
precondition(boxes == [CGRect(x: 0, y: 0, width: 2, height: 2),
                       CGRect(x: 3, y: 1, width: 1, height: 2)])
print("components =", boxes.count)
