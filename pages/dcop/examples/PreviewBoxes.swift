import CoreGraphics
import Foundation

struct Mark: Decodable {
    let label: String
    let box: [Int]  // top, left, bottom, right
}

enum ParseError: Error { case invalidBox }

func boxes(_ data: Data, crop: CGRect) throws -> [CGRect] {
    let marks = try JSONDecoder().decode([Mark].self, from: data)
    return try marks.map { mark in
        let v = mark.box
        guard !mark.label.isEmpty, v.count == 4,
              v.allSatisfy({ (0...1000).contains($0) }),
              v[0] < v[2], v[1] < v[3] else { throw ParseError.invalidBox }

        let sx = crop.width / 1000
        let sy = crop.height / 1000
        return CGRect(x: crop.minX + CGFloat(v[1]) * sx,
                      y: crop.minY + CGFloat(v[0]) * sy,
                      width: CGFloat(v[3] - v[1]) * sx,
                      height: CGFloat(v[2] - v[0]) * sy)
    }
}
// ---
func aspectFill(_ box: CGRect, frame: CGSize, view: CGSize) -> CGRect {
    let s = max(view.width / frame.width, view.height / frame.height)
    let x = (view.width - frame.width * s) / 2
    let y = (view.height - frame.height * s) / 2
    return CGRect(x: x + box.minX * s, y: y + box.minY * s,
                  width: box.width * s, height: box.height * s)
}

let example = #"[{"label":"R","box":[525,300,675,450]}]"#
let data = CommandLine.arguments.count == 2
    ? try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
    : Data(example.utf8)
let crop = CGRect(x: 400, y: 120, width: 400, height: 400)
let rects = try boxes(data, crop: crop)
for rect in rects {
    let preview = aspectFill(rect, frame: CGSize(width: 1280, height: 800),
                             view: CGSize(width: 400, height: 400))
    print(preview)
}
if CommandLine.arguments.count == 1 {
    precondition(rects == [CGRect(x: 520, y: 330, width: 60, height: 60)])
    let empty = try boxes(Data("[]".utf8), crop: crop)
    precondition(empty.isEmpty)
    precondition((try? boxes(Data("[".utf8), crop: crop)) == nil)
}
