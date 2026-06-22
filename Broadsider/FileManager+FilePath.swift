//
//  FileManager+FilePath.swift
//  Broadsider
//
//  Created by Jeff Watkins on 20/06/2026.
//
import Foundation
import System

extension FileManager {

    func contentsOfDirectory(atPath path: FilePath) throws -> [FilePath] {
        try self.contentsOfDirectory(atPath: path.string).map({ FilePath($0) })
    }

    func contentsOfDirectory(atPath path: FilePath, matching glob: String) throws -> [FilePath] {
        let contents = try self.contentsOfDirectory(atPath: path.string)
        let matches = contents.filter { fnmatch(glob, $0, 0) == 0 }
        return matches.map { FilePath($0) }
    }
    
}
