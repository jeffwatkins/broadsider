//
//  DocumentResource.swift
//  Broadsider
//
//  Created by Jeff Watkins on 19/06/2026.
//
import Foundation
import System

class DocumentResource: Codable {
    /// Where is this document relative to the enclosing index
    let folder: FilePath
    /// A short summary of the document
    var summary: String
    /// The primary URL for this resource
    var primaryURL: URL?
    /// What words appeared in this Document?
    var words: Set<String>
    var year: String

    init(folder: FilePath, summary: String, words: Set<String>, primaryURL: URL?, year: String) {
        self.folder = folder
        self.summary = summary
        self.words = words
        self.primaryURL = primaryURL
        self.year = year
    }

    enum CodingKeys: CodingKey {
        case folder
        case summary
        case words
        case primaryURL
        case year
    }

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let summary = try container.decode(String.self, forKey: .summary)
        let words = try container.decode([String].self, forKey: .words)
        let folder = try container.decode(String.self, forKey: .folder)
        let url = try container.decodeIfPresent(String.self, forKey: .primaryURL)
        let year = try container.decode(String.self, forKey: .year)

        self.folder = FilePath(folder)
        self.summary = summary
        self.words = Set(words)
        self.year = year

        if let url {
            self.primaryURL = URL(string: url)
        } else {
            self.primaryURL = nil
        }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        let folder = self.folder.string
        let words = self.words.map({$0})

        try container.encode(words, forKey: .words)
        try container.encode(folder, forKey: .folder)
        try container.encode(self.summary, forKey: .summary)
        try container.encode(self.primaryURL?.absoluteString, forKey: .primaryURL)
        try container.encode(self.year, forKey: .year)
    }

}

extension DocumentResource: Equatable {
    static func == (lhs: borrowing DocumentResource, rhs: borrowing DocumentResource) -> Bool {
        guard lhs.summary.localizedStandardCompare(rhs.summary) == .orderedSame else { return false }
        guard lhs.folder == rhs.folder else { return false }
        guard lhs.words == rhs.words else { return false }
        return true
    }
}

extension DocumentResource: Hashable {
    func hash(into hasher: inout Hasher) {
        hasher.combine(self.summary)
        hasher.combine(self.folder.string)
        hasher.combine(self.words)
    }
}
