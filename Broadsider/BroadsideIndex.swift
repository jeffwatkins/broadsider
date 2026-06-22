import Foundation
import System

struct ResourceMatch {
    let resource: DocumentResource
    var words: Set<String> = []
}

struct BroadsideIndex {
    /// A mapping of word to document resource
    private var words: [String: [DocumentResource]] = [:]
    private var dirty: Bool = false

    typealias DecoderType = JSONDecoder
    typealias EncoderType = JSONEncoder

    func save(to indexFile: FilePath) throws {
        guard let url = URL(filePath: indexFile) else { return }
        guard self.dirty else { return }

        let encoder = EncoderType()
        let data = try encoder.encode(self)
        try data.write(to: url, options: .atomic)
    }

    static func from(_ indexFile: FilePath) -> BroadsideIndex {
        let folder = indexFile.removingLastComponent()

        if let url = URL(filePath: indexFile), let data = try? Data(contentsOf: url) {
            let decoder = DecoderType()
            if let index = try? decoder.decode(BroadsideIndex.self, from: data) {
                return index
            }
        }

        // There was no stored index, so let's create one
        var index = BroadsideIndex()
        let filemanager = FileManager()
        let summaryExtractor = METSExtractor()
        let wordsExtractor = AltoExtractor()

        filemanager.changeCurrentDirectoryPath(folder.string)

        if let subpaths = try? filemanager.contentsOfDirectory(atPath: folder.string) {
            for subfolder in subpaths.map({ FilePath($0) }) {
                var summary: String
                var primaryURL: URL?
                var year: String
                
                var isDirectory: ObjCBool = false
                guard filemanager.fileExists(atPath: subfolder.string, isDirectory: &isDirectory) else {
                    continue
                }
                guard isDirectory.boolValue else { continue }

                let summaryFile = subfolder.appending(subfolder.lastComponent!.string.appending("-mets.xml"))

                do {
                    (summary, primaryURL, year) = try summaryExtractor.extractSummary(from: summaryFile)
                } catch {
                    print("Failed to extract summary")
                    continue
                }

                // Handle ALTO files
                let altoFolder = subfolder.appending("alto")
                guard filemanager.fileExists(atPath: altoFolder.string, isDirectory: &isDirectory) else { continue }
                guard isDirectory.boolValue else { continue }
                guard let altoPaths = try? filemanager.contentsOfDirectory(atPath: altoFolder.string) else { continue }

                for altoFile in altoPaths.map({ altoFolder.appending($0) }) {
                    do {
                        let words = try wordsExtractor.extractWords(from: altoFile)
                        let resource = DocumentResource(folder: subfolder, summary: summary, words: words, primaryURL: primaryURL, year: year)

                        index.add(resource: resource)
                    } catch {
                        print("Failed to extract words from: \(altoFile)")
                    }
                }
            }
        }

        return index
    }

    func resources(matching words: [String]) -> [ResourceMatch] {
        var matches : [DocumentResource : ResourceMatch] = [:]

        for word in words {
            guard let wordResources = self.words[word] else { continue }
            for resource in wordResources {
                var resourceMatch = matches[resource, default: ResourceMatch(resource: resource)]
                resourceMatch.words.insert(word)
                matches[resource] = resourceMatch
            }
        }

        let sorted = matches.values.sorted { (lhs: ResourceMatch, rhs: ResourceMatch) in
            if let lhsYear = Int(lhs.resource.year),
               let rhsYear = Int(rhs.resource.year) {
                return lhsYear < rhsYear
            }

            return lhs.resource.year < rhs.resource.year
        }

        return sorted
    }

    init() {
    }

    private mutating func add(resource: DocumentResource) {
        self.dirty = true
        for word in resource.words {
            var currentResources = self.words[word, default: []]
            currentResources.append(resource)
            self.words[word] = currentResources
        }
    }

}

extension BroadsideIndex: Codable {

    static let currentVersion = 2

    enum IndexError: Error {
        case invalidIndexVersion
    }

    enum CodingKeys: CodingKey {
        case version
        case resources
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let version = try container.decodeIfPresent(Int.self, forKey: .version),
              version == Self.currentVersion else {
            throw IndexError.invalidIndexVersion
        }

        let resources = try container.decode([DocumentResource].self, forKey: .resources)
        for resource in resources {
            self.add(resource: resource)
        }

        // Not dirty after decoding.
        self.dirty = false
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.currentVersion, forKey: .version)
        var resources: Set<DocumentResource> = []

        for entry in self.words {
            resources = resources.union(entry.value)
        }

        try container.encode(Array(resources), forKey: .resources)
    }

}
