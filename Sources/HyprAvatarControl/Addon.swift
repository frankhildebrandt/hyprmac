/// An installed add-on. The revision gives every version its own address on the page.
package struct Addon: Equatable, Sendable {
  package let manifest: AddonManifest
  package let revision: Int

  package init(manifest: AddonManifest, revision: Int) {
    self.manifest = manifest
    self.revision = revision
  }

  package var source: String { address(manifest.main) }

  /// Where the page finds a file of the add-on.
  package func address(_ file: String) -> String { "/addons/\(manifest.id)/\(revision)/\(file)" }
}
