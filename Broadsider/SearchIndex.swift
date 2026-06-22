//
//  SearchIndex.swift
//  Broadsider
//
//  Created by Jeff Watkins on 20/06/2026.
//
import ArgumentParser
import Foundation
import System
import Mustache

@main
struct SearchIndex: ParsableCommand {

    @Option(help: "The folder containing ALTO files.", completion: .directory)
    var folder: String

    @Option(help: "The folder where output should be written. If not specified, output is written to the console.", completion: .directory)
    var output: String?

    @Option(help: "The name of the index file.")
    var indexFileName = ".broadsider-index"

    @Argument(help: "Words to find in the index.")
    var query: [String]

    @Option(help: "The template file to use when formatting the output.", completion: .file(extensions: [".html", ".xhtml", ".md", ".markdown", ".txt"]))
    var templateFile: String?

    static var textExtensions: [String] { [".md", ".markdown", ".txt"] }

    func fetchTemplate() throws -> Template {
        guard let templateFile else {
            return try Template(string: """
                {{% CONTENT_TYPE:TEXT }}
                Query: {{# each(terms) }}{{.}}{{^@last}}, {{/}}{{/}}
                
                {{#matches}}
                Document matched: {{# each(terms) }}{{.}}{{^@last}}, {{/}}{{/}}
                =================

                {{summary}}

                {{#images}}
                * {{.}}
                {{/images}}
                {{/matches}}
                """)
        }

        var configuration = Configuration()

        if let fileExtension = FilePath(templateFile).extension,
           Self.textExtensions.contains(fileExtension) {
            configuration.contentType = .text
        }

        let template = try Template(path: templateFile, configuration: configuration)
        return template
    }

    enum SearchIndexError: Error {
        case realpath(String)
    }

    func resolvePath(_ path: String) throws -> FilePath {
        let standardised = URL(filePath: path).standardizedFileURL.path
        return FilePath(standardised)
    }

    func run() throws {
        let template = try self.fetchTemplate()
        let sourceFolder = try resolvePath(self.folder)
        let outputFolder: FilePath?

        if let output {
            outputFolder = try resolvePath(output)
        } else {
            outputFolder = nil
        }

        let filemanager = FileManager()

        let indexFile = sourceFolder.appending(self.indexFileName)

        let index = BroadsideIndex.from(indexFile)
        let matches = index.resources(matching: query)

        typealias Context = [String:Any]

        var context: Context = [
            "terms": query
        ]
        var allMatches: [Context] = []

        if let outputFolder {
            print("output: \(outputFolder.string)")
            try filemanager.createDirectory(atPath: outputFolder.string, withIntermediateDirectories: true)
        }

        for match in matches {
            let srcFolder = sourceFolder.pushing(match.resource.folder)
            let srcImagesFolder = srcFolder.pushing("image")
            let images = try filemanager.contentsOfDirectory(atPath: srcImagesFolder.string)
            let matchImages = images.map({ match.resource.folder.pushing("image").appending($0).string })

            allMatches.append([
                "terms": match.words,
                "url": match.resource.primaryURL?.absoluteString ?? "",
                "summary": match.resource.summary,
                "images": matchImages,
                "year": match.resource.year
            ])

            if let outputFolder {
                let destFolder = outputFolder.pushing(match.resource.folder)
                let destImagesFolder = destFolder.pushing("image")

                try filemanager.createDirectory(atPath: destImagesFolder.string, withIntermediateDirectories: true)
                for image in images {
                    let srcImagePath = srcImagesFolder.appending(image)
                    let destImagePath = destImagesFolder.appending(image)
                    do {
                        try filemanager.copyItem(atPath: srcImagePath.string, toPath: destImagePath.string)
                    } catch CocoaError.fileWriteFileExists {
                        // When file exists, just ignore it.
                    }
                }
            }
        }

        context["matches"] = allMatches

        template.register(StandardLibrary.each, forKey: "each")
        template.register(StandardLibrary.javascriptEscape, forKey: "javascriptEscape")
        template.register(StandardLibrary.HTMLEscape, forKey: "htmlEscape")
        template.register(StandardLibrary.URLEscape, forKey: "URLEscape")

        let render = try template.render(context)

        if let outputFolder {
            let outputFile = outputFolder.pushing("index.html")
            try render.write(to: URL(filePath: outputFile.string), atomically: true, encoding: .utf8)
        } else {
            print(render)
        }

        try index.save(to: indexFile)
    }
}
