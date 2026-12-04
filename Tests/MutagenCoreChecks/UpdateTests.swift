import Foundation
import MutagenCore

func checkUpdates(_ checks: CheckRunner) {
  checks.test("app versions compare numerically") {
    try checks.equal(AppVersion("v1.2.3")?.description, "1.2.3", "v prefix")
    try checks.equal(AppVersion("0.2")?.description, "0.2.0", "short version")
    try checks.expect(AppVersion("1.10.0")! > AppVersion("1.9.9")!, "numeric compare")
    try checks.expect(AppVersion("2.0.0")! > AppVersion("1.99.99")!, "major compare")
    try checks.expect(AppVersion("1.2.3-beta") == nil, "prerelease tags are rejected")
  }

  checks.test("update release decoding selects zip and checksum") {
    let json = """
      {
        "tag_name": "v0.2.0",
        "name": "Mutagen 0.2.0",
        "body": "- Added in-app updates",
        "html_url": "https://github.com/ConvolutedDog/mutagen-app/releases/tag/v0.2.0",
        "assets": [
          {
            "name": "MutagenApp-0.2.0.zip.sha256",
            "browser_download_url": "https://github.com/ConvolutedDog/mutagen-app/releases/download/v0.2.0/MutagenApp-0.2.0.zip.sha256"
          },
          {
            "name": "MutagenApp-0.2.0.zip",
            "browser_download_url": "https://github.com/ConvolutedDog/mutagen-app/releases/download/v0.2.0/MutagenApp-0.2.0.zip"
          }
        ]
      }
      """
    let release = try UpdateSupport.decodeRelease(from: Data(json.utf8))
    try checks.equal(release.version.description, "0.2.0", "version")
    try checks.equal(release.zipName, "MutagenApp-0.2.0.zip", "zip asset")
    try checks.equal(release.checksumName, "MutagenApp-0.2.0.zip.sha256", "checksum asset")
    try checks.equal(release.notes, "- Added in-app updates", "notes")
  }

  checks.test("update checksums are parsed and verified") {
    let expected = UpdateSupport.sha256Hex(Data("hello".utf8))
    try checks.equal(
      expected,
      "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824",
      "sha256")
    try checks.equal(
      UpdateSupport.checksumToken("\(expected)  MutagenApp-0.2.0.zip"),
      expected,
      "checksum token")
    try checks.expect(
      UpdateSupport.checksumToken("not-a-checksum") == nil, "invalid checksum")
  }

  checks.test("update repository URLs target the configured GitHub repo") {
    let repository = GitHubUpdateRepository.mutagenApp
    try checks.equal(repository.owner, "ConvolutedDog", "owner")
    try checks.equal(repository.name, "mutagen-app", "repo")
    try checks.equal(
      repository.latestReleaseURL.absoluteString,
      "https://api.github.com/repos/ConvolutedDog/mutagen-app/releases/latest",
      "API URL")
  }

  checks.test("update errors explain rate limits and missing releases") {
    try checks.equal(
      UpdateError.rateLimited.errorDescription,
      "GitHub's API rate limit has been reached. Try again later.",
      "rate limit copy")
    let noReleases = UpdateError.noReleases.errorDescription ?? ""
    try checks.expect(noReleases.contains("public"), "public-repo guidance")
    try checks.expect(noReleases.contains(".zip"), "zip asset guidance")
    try checks.expect(noReleases.contains(".sha256"), "checksum asset guidance")
    try checks.expect(
      UpdateError.missingAsset("zip").errorDescription?.contains("zip") == true,
      "missing asset copy")
    try checks.expect(
      UpdateError.notWritable("/Applications").errorDescription?
        .contains("~/Applications") == true,
      "writable install guidance")
  }

  checks.test("update accepts ad-hoc signatures only when current install is ad-hoc") {
    try checks.expect(
      UpdateSupport.acceptsCodeSignature(
        candidatePassesStrict: true, currentPassesStrict: false),
      "Developer ID candidate always ok")
    try checks.expect(
      UpdateSupport.acceptsCodeSignature(
        candidatePassesStrict: false, currentPassesStrict: false),
      "ad-hoc can replace ad-hoc")
    try checks.expect(
      !UpdateSupport.acceptsCodeSignature(
        candidatePassesStrict: false, currentPassesStrict: true),
      "ad-hoc must not replace Developer ID")
  }

  checks.test("update release decoding rejects missing zip assets") {
    let json = """
      {
        "tag_name": "v0.2.0",
        "name": "Mutagen 0.2.0",
        "body": "",
        "html_url": "https://github.com/ConvolutedDog/mutagen-app/releases/tag/v0.2.0",
        "assets": []
      }
      """
    do {
      _ = try UpdateSupport.decodeRelease(from: Data(json.utf8))
      try checks.expect(false, "expected missing asset failure")
    } catch let error as UpdateError {
      try checks.equal(error, .missingAsset("MutagenApp-0.2.0.zip"), "missing zip")
    }
  }
}
