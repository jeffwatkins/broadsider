//
//  AltoExtractor.swift
//  Broadsider
//
//  Created by Jeff Watkins on 19/06/2026.
//

import Foundation
import System

private class AltoExtractorDelegate: NSObject, XMLParserDelegate {

    func parserDidStartDocument(_ parser: XMLParser) {
        self.words = []
    }

    func parserDidEndDocument(_ parser: XMLParser) {
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        guard elementName == "String" else { return }
        guard let content = attributeDict["CONTENT"] else { return }
        self.words.insert(content.lowercased().trimmingCharacters(in: .punctuationCharacters))
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
    }

//    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
//        guard let newString = String(data: CDATABlock, encoding: .utf8) else { return }
//        self.title.append(newString)
//    }
//
//    func parser(_ parser: XMLParser, foundCharacters string: String) {
//        self.title.append(string)
//    }

    private(set) var words: Set<String> = []
}

struct AltoExtractor {

    private let delegate = AltoExtractorDelegate()

    func extractWords(from filePath: FilePath) throws -> Set<String> {
        guard let url = URL(filePath: filePath) else { return [] }

        let data = try Data(contentsOf: url)
        let parser = XMLParser(data: data)
        parser.delegate = self.delegate

        parser.parse()
        return self.delegate.words
    }

}
