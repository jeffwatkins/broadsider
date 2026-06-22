//
//  METSExtractor.swift
//  Broadsider
//
//  Created by Jeff Watkins on 19/06/2026.
//

import Foundation
import System

private class METSExtractorDelegate: NSObject, XMLParserDelegate {

    func parserDidStartDocument(_ parser: XMLParser) {
    }

    func parserDidEndDocument(_ parser: XMLParser) {
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        guard let nextState = self.nextState(for: elementName, attributes: attributeDict) else { return }
        self.state = nextState
        self.tagContent = ""
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {

        guard self.shouldApplyTagContent(elementName) else { return }
        self.assignTagContent()
        self.state = .idle
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        guard self.state != .idle else { return }
        guard let newString = String(data: CDATABlock, encoding: .utf8) else { return }
        
        self.tagContent.append(newString)
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard self.state != .idle else { return }
        self.tagContent.append(string)
    }

    func assignTagContent() {
        switch self.state {
            case .idle:
                break
            case .title:
                self.title = self.tagContent
            case .url:
                self.url = URL(string: self.tagContent)
            case .year:
                self.year = self.tagContent
        }
        self.tagContent = ""
    }

    enum State {
        case idle
        case title
        case url
        case year

        var tag: String? {
            switch self {
                case .idle:
                    return nil
                case .title:
                    return "mods:title"
                case .url:
                    return "mods:url"
                case .year:
                    return "mods:dateIssued"
            }
        }

        static var statesWithContent: [State] = [.title, .url, .year]
        static var tagsWithContent: [String] = Self.statesWithContent.compactMap({ $0.tag })
    }

    private func shouldApplyTagContent(_ element: String) -> Bool {
        return State.tagsWithContent.contains(element)
    }

    private func nextState(for element: String, attributes: [String: String]) -> State? {
        guard let state = State.statesWithContent.first(where: { $0.tag == element }) else { return nil }

        if state == .year {
            guard attributes["encoding"] == "marc" else { return nil }
        }

        return state
    }

    private(set) var title: String = ""
    private(set) var url: URL? = nil
    private(set) var year: String = ""

    private var tagContent: String = ""
    private var state: State = .idle
}

struct METSExtractor {

    private let delegate = METSExtractorDelegate()

    func extractSummary(from filePath: FilePath) throws -> (String, URL?, String) {
        guard let url = URL(filePath: filePath) else { return ("", nil, "") }

        let data = try Data(contentsOf: url)
        let parser = XMLParser(data: data)
        parser.delegate = self.delegate

        parser.parse()
        return (self.delegate.title, self.delegate.url, self.delegate.year)
    }

}
