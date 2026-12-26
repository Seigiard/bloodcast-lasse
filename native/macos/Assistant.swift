import Foundation
import FoundationModels
import Vision

@main
struct Assistant {
    static func main() async {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        do {
            if CommandLine.arguments.dropFirst().first == "ocr" {
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                try VNImageRequestHandler(data: input).perform([request])
                let lines = request.results?.compactMap { $0.topCandidates(1).first?.string } ?? []
                print(lines.joined(separator: "\n"))
            } else if #available(macOS 26, *), SystemLanguageModel.default.isAvailable,
                      let prompt = String(data: input, encoding: .utf8) {
                let session = LanguageModelSession(instructions: "You are a desktop launcher assistant. Answer concisely in the user's language. Use plain text.")
                let answer = try await session.respond(to: prompt)
                print(answer.content)
            } else {
                exit(2)
            }
        } catch {
            exit(1)
        }
    }
}
