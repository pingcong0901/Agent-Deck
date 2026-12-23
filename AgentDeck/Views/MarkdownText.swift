import SwiftUI

/// Shows Markdown with headings, lists and copyable code blocks.
struct MarkdownText: View {
    private let blocks: [Block]

    init(_ source: String) {
        blocks = Block.parse(source)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func view(for block: Block) -> some View {
        switch block {
        case .heading(let level, let text):
            Text(inline(text)).font(level == 1 ? .title2.bold() : .headline).padding(.top, 6)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(verbatim: "•").foregroundStyle(.secondary)
                Text(inline(text))
            }
        case .text(let text):
            Text(inline(text))
        case .code(let code):
            CodeBlock(code: code)
        }
    }

    private func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    enum Block {
        case heading(Int, String)
        case bullet(String)
        case text(String)
        case code(String)

        static func parse(_ source: String) -> [Block] {
            var blocks: [Block] = []
            var paragraph: [String] = []
            var code: [String]?

            func endParagraph() {
                if !paragraph.isEmpty { blocks.append(.text(paragraph.joined(separator: "\n"))) }
                paragraph = []
            }

            for line in source.components(separatedBy: "\n") {
                if line.hasPrefix("```") {
                    if let finished = code {
                        blocks.append(.code(finished.joined(separator: "\n")))
                        code = nil
                    } else {
                        endParagraph()
                        code = []
                    }
                } else if code != nil {
                    code?.append(line)
                } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                    endParagraph()
                } else if line.hasPrefix("#") {
                    endParagraph()
                    let level = line.prefix { $0 == "#" }.count
                    blocks.append(.heading(level, line.dropFirst(level).trimmingCharacters(in: .whitespaces)))
                } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                    endParagraph()
                    blocks.append(.bullet(String(line.dropFirst(2))))
                } else {
                    paragraph.append(line)
                }
            }
            if let code { blocks.append(.code(code.joined(separator: "\n"))) }
            endParagraph()
            return blocks
        }
    }
}

struct CodeBlock: View {
    let code: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            Text(verbatim: code)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .padding(16)
                .padding(.trailing, 40)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: .rect(cornerRadius: 18))
        .overlay(alignment: .topTrailing) {
            Button("Copy", systemImage: "square.on.square") { UIPasteboard.general.string = code }
                .labelStyle(.iconOnly)
                .font(.footnote)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .padding(14)
        }
    }
}
