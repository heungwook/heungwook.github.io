import Foundation
import CoreGraphics

struct Address: Hashable, Sendable {
    let sheet: Int
    let cell: Int
}

func indexBoxes(_ boxes: [CGRect], side: Int) -> [Address: CGRect] {
    precondition(side > 0)
    let capacity = side * side
    var map: [Address: CGRect] = [:]
    for (offset, box) in boxes.enumerated() {
        let id = Address(sheet: offset / capacity + 1,
                         cell: offset % capacity + 1)
        map[id] = box
    }
    return map
}

func destination(box: CGRect, clipped: CGRect, target: CGRect) -> CGRect {
    let scale = target.width / max(box.width, box.height)
    return CGRect(
        x: target.midX - (box.midX - clipped.minX) * scale,
        y: target.midY - (box.midY - clipped.minY) * scale,
        width: clipped.width * scale, height: clipped.height * scale
    )
}
// ---
struct Answer: Decodable, Sendable {
    let cell: Int
    let letter: String
    let confidence: Int
}
enum SheetError: Error { case invalid }

func validate(_ data: Data, occupied: Int) throws -> [Answer] {
    let items = try JSONDecoder().decode([Answer].self, from: data)
    guard occupied > 0, !items.isEmpty else { throw SheetError.invalid }
    var seen = Set<Int>()
    for item in items {
        guard (1...occupied).contains(item.cell),
              seen.insert(item.cell).inserted,
              item.letter.utf8.count == 1, let byte = item.letter.utf8.first,
              (65...90).contains(byte),
              (0...100).contains(item.confidence)
        else { throw SheetError.invalid }
    }
    return items
}
// ---
enum Outcome: Sendable {
    case valid([Answer])
    case invalid
}

func read(_ payloads: [Data], occupancy: [Int], limit: Int) async -> [Outcome] {
    precondition(limit > 0 && occupancy.count == payloads.count)
    return await withTaskGroup(of: (Int, Outcome).self) { group in
        var results = [Outcome](repeating: .invalid, count: payloads.count)
        var next = 0
        func submit() {
            guard next < payloads.count else { return }
            let k = next
            next += 1
            group.addTask {
                do {
                    let answers = try validate(payloads[k], occupied: occupancy[k])
                    return (k, .valid(answers))
                } catch {
                    return (k, .invalid)
                }
            }
        }

        for _ in 0..<min(limit, payloads.count) { submit() }
        while let (k, answer) = await group.next() {
            results[k] = answer
            submit()
        }
        return results
    }
}
// ---
var boxes = (0..<33).map { i in
    CGRect(x: 40 + (i % 8) * 35, y: 20 + (i / 8) * 25, width: 20, height: 20)
}
boxes[0]  = CGRect(x: 70,  y: 130, width: 20, height: 20)
boxes[16] = CGRect(x: 300, y: 80, width: 20, height: 20)
let positions = indexBoxes(boxes, side: 4)
let replies = [
    #"[{"cell":1,"letter":"B","confidence":93}]"#,
    #"[{"cell":1,"letter":"R","confidence":87}]"#,
    #"[{"cell":2,"letter":"Z","confidence":92}]"#
].map { Data($0.utf8) }

let results = await read(replies, occupancy: [16, 16, 1], limit: 2)
for (k, result) in results.enumerated() {
    guard case let .valid(items) = result else {
        print("invalid sheet", k + 1)
        continue
    }
    for item in items {
        let id = Address(sheet: k + 1, cell: item.cell)
        guard let box = positions[id] else { continue }
        print(item.letter, Int(box.midX), Int(box.midY))
    }
}

let clipped = CGRect(x: 0, y: 10, width: 13, height: 16)
let glyph = CGRect(x: 1, y: 14, width: 8, height: 8)
let dest = destination(box: glyph, clipped: clipped,
                       target: CGRect(x: 0, y: 0, width: 80, height: 80))
precondition(dest.midX != 40 && dest.minX + 5 * 10 == 40)
let dup = Data((#"[{"cell":1,"letter":"A","confidence":72},"# +
                #"{"cell":1,"letter":"B","confidence":87}]"#).utf8)
precondition((try? validate(dup, occupied: 2)) == nil)
