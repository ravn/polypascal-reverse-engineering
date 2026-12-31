import Foundation
import PDFKit
import Vision
import CoreGraphics

func usage() -> Never {
    fputs("Usage: ocr_vision <input.pdf> <output.txt> [lang1,lang2,...]\n", stderr)
    exit(2)
}

func renderPage(_ page: PDFPage, dpi: CGFloat = 300.0) -> CGImage? {
    let bounds = page.bounds(for: .mediaBox)
    let scale = dpi / 72.0
    let width = max(1, Int((bounds.width * scale).rounded()))
    let height = max(1, Int((bounds.height * scale).rounded()))
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: width * 4,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else { return nil }

    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -bounds.origin.x, y: -bounds.origin.y)
    page.draw(with: .mediaBox, to: ctx)
    return ctx.makeImage()
}

func recognizeText(in image: CGImage, languages: [String]) throws -> String {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    request.recognitionLanguages = languages

    let handler = VNImageRequestHandler(cgImage: image, options: [:])
    try handler.perform([request])

    guard let observations = request.results, !observations.isEmpty else {
        return ""
    }

    // Extract (text, minX, midY, height)
    struct Box {
        let text: String
        let minX: CGFloat
        let midY: CGFloat
        let height: CGFloat
    }

    var boxes: [Box] = []
    for obs in observations {
        guard let top = obs.topCandidates(1).first else { continue }
        let bb = obs.boundingBox
        boxes.append(Box(text: top.string, minX: bb.minX, midY: bb.midY, height: bb.height))
    }
    guard !boxes.isEmpty else { return "" }

    let sortedHeights = boxes.map(\.height).sorted()
    let medianHeight = sortedHeights[sortedHeights.count / 2]
    let yTol = max(0.004, medianHeight * 0.5)

    // Sort top-to-bottom (descending midY in normalized Vision coords)
    boxes.sort { $0.midY > $1.midY }

    var lines: [[Box]] = []
    for box in boxes {
        if let lastIdx = lines.indices.last,
           let first = lines[lastIdx].first,
           abs(box.midY - first.midY) < yTol {
            lines[lastIdx].append(box)
        } else {
            lines.append([box])
        }
    }

    let renderedLines = lines.map { line in
        line.sorted { $0.minX < $1.minX }
            .map(\.text)
            .joined(separator: "  ")
    }
    return renderedLines.joined(separator: "\n")
}

let args = CommandLine.arguments
if args.count < 3 {
    usage()
}

let pdfURL = URL(fileURLWithPath: args[1])
let outURL = URL(fileURLWithPath: args[2])
let langs = (args.count >= 4 ? args[3] : "da-DK,en-US")
    .split(separator: ",")
    .map { String($0).trimmingCharacters(in: .whitespaces) }

guard let doc = PDFDocument(url: pdfURL) else {
    fputs("Failed to open PDF: \(pdfURL.path)\n", stderr)
    exit(1)
}

// Check supported languages for .accurate
let probeReq = VNRecognizeTextRequest()
probeReq.recognitionLevel = .accurate
let supported = (try? probeReq.supportedRecognitionLanguages()) ?? []
let activeLangs = langs.filter { supported.contains($0) }
if activeLangs.count != langs.count {
    fputs("Note: requested \(langs), supported subset \(activeLangs) (all supported: \(supported))\n", stderr)
}
let finalLangs = activeLangs.isEmpty ? ["en-US"] : activeLangs

let t0 = Date()
var output = ""
let pageCount = doc.pageCount
for i in 0..<pageCount {
    autoreleasepool {
        guard let page = doc.page(at: i), let img = renderPage(page, dpi: 300.0) else {
            output += "\n===== PDF page \(i + 1) =====\n[render failed]\n"
            return
        }
        if img.width > img.height {
            let half = img.width / 2
            let leftRect = CGRect(x: 0, y: 0, width: half, height: img.height)
            let rightRect = CGRect(x: half, y: 0, width: img.width - half, height: img.height)
            for (label, rect) in [("left", leftRect), ("right", rightRect)] {
                guard let sub = img.cropping(to: rect) else {
                    output += "\n===== PDF page \(i + 1) (\(label)) =====\n[crop failed]\n"
                    continue
                }
                do {
                    let txt = try recognizeText(in: sub, languages: finalLangs)
                    output += "\n===== PDF page \(i + 1) (\(label)) =====\n\(txt)\n"
                } catch {
                    output += "\n===== PDF page \(i + 1) (\(label)) =====\n[ocr error: \(error)]\n"
                }
            }
        } else {
            do {
                let txt = try recognizeText(in: img, languages: finalLangs)
                output += "\n===== PDF page \(i + 1) =====\n\(txt)\n"
            } catch {
                output += "\n===== PDF page \(i + 1) =====\n[ocr error: \(error)]\n"
            }
        }
    }
    if (i + 1) % 10 == 0 || i + 1 == pageCount {
        fputs("pages 1-\(i + 1)/\(pageCount) done\n", stderr)
    }
}

try output.write(to: outURL, atomically: true, encoding: .utf8)
let elapsed = Date().timeIntervalSince(t0)
print(String(format: "Wrote %@ (%d bytes) in %.2fs [langs=%@]", outURL.path, output.utf8.count, elapsed, finalLangs.joined(separator: ",")))
