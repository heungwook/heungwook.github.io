import Foundation
import Vision
import CoreML

struct Detector {
    let size: CGSize
    let request: VNCoreMLRequest

    init(_ model: MLModel) throws {
        let inputs = model.modelDescription.inputDescriptionsByName.values
        guard let image = inputs.compactMap({ $0.imageConstraint }).first
        else { throw DetectionError.layout }

        size = CGSize(width: image.pixelsWide, height: image.pixelsHigh)
        request = VNCoreMLRequest(model: try VNCoreMLModel(for: model))
        request.imageCropAndScaleOption = .scaleFit
    }

    func run(upright: CVPixelBuffer) throws -> [Hit] {
        let handler = VNImageRequestHandler(cvPixelBuffer: upright, options: [:])
        try handler.perform([request])
        let first = request.results?.first
        guard let result = first as? VNCoreMLFeatureValueObservation,
              let rows = result.featureValue.multiArrayValue
        else { throw DetectionError.layout }

        let frame = CGSize(width: CVPixelBufferGetWidth(upright),
                           height: CVPixelBufferGetHeight(upright))
        return try unpack(rows, frame: frame, input: size)
    }
}
// ---
enum DetectionError: Error { case layout }
struct Hit {
    let rect: CGRect
    let score: Double
    let label: Int
}

func unpack(_ rows: MLMultiArray, frame: CGSize, input: CGSize) throws -> [Hit] {
    let dims = rows.shape.map { $0.intValue }
    guard dims.count == 3, dims[0] == 1, dims[2] == 6,
          rows.dataType == .float32,
          min(frame.width, frame.height, input.width, input.height) > 0
    else { throw DetectionError.layout }

    let scale = min(input.width / frame.width, input.height / frame.height)
    let dx = (input.width  - scale * frame.width)  / 2
    let dy = (input.height - scale * frame.height) / 2
    let bounds = CGRect(origin: .zero, size: frame)
    return (0..<dims[1]).compactMap { row in
        func value(_ column: Int) -> Double {
            let index = [0, row, column].map { NSNumber(value: $0) }
            return rows[index].doubleValue
        }
        let v = (0..<6).map(value)
        guard v.allSatisfy({ $0.isFinite }),
              v[2] > v[0], v[3] > v[1],
              let label = Int(exactly: v[5]), label >= 0 else { return nil }
        let box = CGRect(x: (v[0] - dx) / scale, y: (v[1] - dy) / scale,
                         width: (v[2] - v[0]) / scale,
                         height: (v[3] - v[1]) / scale)
        let visible = box.intersection(bounds)
        guard !visible.isEmpty else { return nil }
        return Hit(rect: visible, score: v[4], label: label)
    }
}
// ---
let rows = try MLMultiArray(shape: [1, 2, 6], dataType: .float32)
let data: [Double] = [
    159.375, 175, 184.375, 200, 0.9, 0,
    10, 10, 20, 20, 0.7, 1
]
for (i, item) in data.enumerated() { rows[i] = NSNumber(value: item) }

let hits = try unpack(rows, frame: CGSize(width: 1280, height: 800),
                      input: CGSize(width: 400, height: 400))
precondition(hits.count == 1)
let rect = hits[0].rect
precondition(rect == CGRect(x: 510, y: 320, width: 80, height: 80))
print("center =", Int(rect.midX), Int(rect.midY))
