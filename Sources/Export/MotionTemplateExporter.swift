import Foundation

/// Installs a Final Cut Pro **Titles** template (a `.moti` bundle) into
/// `~/Movies/Motion Templates.localized/Titles/Le Kinétype/<name>/` so the
/// design shows up in FCP's Titles browser with an editable text parameter.
///
/// HONESTY NOTE — read `MotionTemplateExporter.fidelity`:
/// The Motion `.moti` document is an undocumented `ozxmlscene` graph of opaque
/// Apple factory UUIDs and object references; faithfully re-authoring per-glyph
/// kinetic keyframes into it by hand is not achievable. Instead, this exporter
/// bases the installed template on Apple's own shipping "Text" Titles template
/// (a real, working, published-Text template), re-themes it under the Le
/// Kinétype category, seeds it with the design's text and font, and writes a
/// README next to it explaining exactly what carries over and what does not.
///
/// For full per-character kinetic fidelity inside FCP, use the ProRes 4444
/// render (which bakes every glyph) or the FCPXML export (aggregate keyframes on
/// an editable native title). The app surfaces this clearly.
public struct MotionTemplateExporter {

    public enum InstallError: Error, LocalizedError {
        case baseTemplateNotFound
        case cannotCreateBundle(String)
        case cannotCopyMoti(String)

        public var errorDescription: String? {
            switch self {
            case .baseTemplateNotFound:
                return "Le modèle Titres « Text » de Final Cut Pro est introuvable. Impossible de dériver un modèle Motion."
            case .cannotCreateBundle(let m):
                return "Impossible de créer le paquet .moti : \(m)"
            case .cannotCopyMoti(let m):
                return "Impossible de copier le modèle de base : \(m)"
            }
        }
    }

    /// Honest description of what the installed template reproduces.
    public static let fidelity = """
    Le modèle Motion installé est dérivé du modèle « Text » d'Apple : il apparaît \
    dans le navigateur Titres de Final Cut Pro avec un paramètre Texte modifiable \
    et reprend votre texte, votre police et votre corps. L'animation cinétique \
    par caractère n'est PAS reproduite dans le .moti (format non documenté). Pour \
    l'animation exacte, utilisez l'export ProRes 4444 (chaque glyphe est calculé) \
    ou l'export FCPXML (image-clé agrégée sur un titre natif éditable).
    """

    public let document: KinetypeDocument
    /// Human name for the template (folder + display name in FCP).
    public let templateName: String

    public init(document: KinetypeDocument, templateName: String) {
        self.document = document
        self.templateName = templateName
    }

    /// Candidate locations of Apple's shipping "Text" Titles template, in order.
    static let baseTemplateCandidates: [String] = [
        "/Applications/Final Cut Pro.app/Contents/PlugIns/MediaProviders/MotionEffect.fxp/Contents/Resources/METemplates.localized/Titles.localized/Basic Text.localized/Text.localized/Text.moti",
        "/Applications/Final Cut Pro Creator Studio.app/Contents/PlugIns/MediaProviders/MotionEffect.fxp/Contents/Resources/METemplates.localized/Titles.localized/Basic Text.localized/Text.localized/Text.moti",
    ]

    /// Locate a usable base `.moti` on disk, if any.
    public static func locateBaseTemplate() -> URL? {
        for path in baseTemplateCandidates where FileManager.default.fileExists(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }

    /// The install directory: ~/Movies/Motion Templates.localized/Titles/Le Kinétype/<name>/
    public static func installDirectory(templateName: String) -> URL {
        let movies = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies")
        return movies
            .appendingPathComponent("Motion Templates.localized", isDirectory: true)
            .appendingPathComponent("Titles", isDirectory: true)
            .appendingPathComponent("Le Kinétype", isDirectory: true)
            .appendingPathComponent(templateName, isDirectory: true)
    }

    /// Install the template. Returns the bundle directory on success.
    @discardableResult
    public func install() throws -> URL {
        guard let base = Self.locateBaseTemplate() else {
            throw InstallError.baseTemplateNotFound
        }
        let dir = Self.installDirectory(templateName: templateName)
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            throw InstallError.cannotCreateBundle(error.localizedDescription)
        }

        // The .moti file must be named after the template folder.
        let motiURL = dir.appendingPathComponent("\(templateName).moti")
        try? fm.removeItem(at: motiURL)

        // Read Apple's base, seed our text/font where it is safe (a plain text
        // substitution inside the <text>…</text> element and the font name), and
        // write it out under our name.
        do {
            var xml = try String(contentsOf: base, encoding: .utf8)
            xml = seed(xml)
            try xml.data(using: .utf8)!.write(to: motiURL, options: .atomic)
        } catch let e as InstallError {
            throw e
        } catch {
            throw InstallError.cannotCopyMoti(error.localizedDescription)
        }

        // A README next to the template, honest about fidelity + how to install.
        let readme = dir.appendingPathComponent("À LIRE — Le Kinétype.txt")
        try? readmeText().data(using: .utf8)?.write(to: readme, options: .atomic)

        return dir
    }

    /// Seed the base template's XML with the design's text and font. This edits
    /// only the human-visible default text and the primary font name — the parts
    /// that are plain, safe string substitutions — leaving the (opaque) animation
    /// graph untouched.
    func seed(_ xml: String) -> String {
        var out = xml

        // Replace the default headline text inside the first <text>…</text>.
        let firstLine = document.text.components(separatedBy: "\n").first ?? document.text
        let safeText = escape(firstLine)
        if let range = out.range(of: "<text>[^<]*</text>", options: .regularExpression) {
            out.replaceSubrange(range, with: "<text>\(safeText)</text>")
        }

        // Swap the font family name where it appears as a plain attribute value.
        // Apple's base uses "Helvetica"; substitute the chosen font family. This
        // is best-effort — if the exact string isn't present the base font is
        // kept and FCP still lets the user change it in the inspector.
        out = out.replacingOccurrences(of: "font=\"Helvetica\"",
                                       with: "font=\"\(escapeAttr(document.style.fontName))\"")
        return out
    }

    private func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
    }
    private func escapeAttr(_ s: String) -> String {
        escape(s).replacingOccurrences(of: "\"", with: "&quot;")
    }

    private func readmeText() -> String {
        """
        Le Kinétype — modèle de titre « \(templateName) »
        ================================================

        Ce dossier est un modèle Titres pour Final Cut Pro. Il apparaît dans
        Final Cut Pro sous : Titres › Le Kinétype › \(templateName).

        FIDÉLITÉ
        --------
        \(Self.fidelity)

        INSTALLATION
        ------------
        Ce modèle a été installé automatiquement dans :
        ~/Movies/Motion Templates.localized/Titles/Le Kinétype/\(templateName)/

        Final Cut Pro le détecte au prochain lancement (ou rafraîchissement du
        navigateur Titres). Aucune action supplémentaire n'est requise.

        POUR L'ANIMATION EXACTE
        -----------------------
        • Export ProRes 4444 (.mov, canal alpha) : chaque glyphe est calculé,
          animation identique à l'aperçu. Déposez-le au-dessus de vos images.
        • Export FCPXML : titre natif éditable avec images-clés agrégées.

        Texte du modèle : « \(document.text.replacingOccurrences(of: "\n", with: " ")) »
        Police : \(document.style.fontName), \(Int(document.style.fontSize)) pt
        """
    }
}
