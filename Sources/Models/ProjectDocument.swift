import Foundation

/// One named title within a project. A documentary has dozens of supers, so a
/// project holds many of these and the editor edits one at a time.
public struct TitleDoc: Codable, Sendable, Identifiable, Equatable {
    public var id: UUID
    public var name: String
    public var document: KinetypeDocument

    public init(id: UUID = UUID(), name: String, document: KinetypeDocument = KinetypeDocument()) {
        self.id = id
        self.name = name
        self.document = document
    }

    private enum CodingKeys: String, CodingKey { case id, name, document }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Titre"
        document = try c.decodeIfPresent(KinetypeDocument.self, forKey: .document) ?? KinetypeDocument()
    }
}

/// A saved `.kinetype` project: an ordered list of titles. Versioned so future
/// formats can migrate rather than fail.
public struct TitleProject: Codable, Sendable, Equatable {
    public var version: Int
    public var titles: [TitleDoc]

    public init(version: Int = 1, titles: [TitleDoc]) {
        self.version = version
        self.titles = titles
    }

    /// A fresh project with a single default title.
    public static var starter: TitleProject {
        TitleProject(titles: [TitleDoc(name: "Titre 1", document: KinetypeDocument())])
    }

    private enum CodingKeys: String, CodingKey { case version, titles }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        let decoded = try c.decodeIfPresent([TitleDoc].self, forKey: .titles) ?? []
        titles = decoded.isEmpty ? TitleProject.starter.titles : decoded
    }

    public func encoded() throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(self)
    }

    public static func decoded(from data: Data) throws -> TitleProject {
        try JSONDecoder().decode(TitleProject.self, from: data)
    }
}
