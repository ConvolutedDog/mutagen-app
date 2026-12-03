import Foundation
import MutagenCore

func checkEndpointURLs(_ checks: CheckRunner) {
  checks.test("local path round-trips") {
    let value = try checks.require(EndpointURL.parse("/Users/me/Sites/aurora"), "parse local")
    try checks.equal(value.transport, .local, "transport")
    try checks.equal(value.path, "/Users/me/Sites/aurora", "path")
    try checks.equal(value.formatted, "/Users/me/Sites/aurora", "format")
  }

  checks.test("file URL round-trips to a local path") {
    let value = try checks.require(EndpointURL.parse("file:///tmp/aurora"), "parse file URL")
    try checks.equal(value.transport, .local, "transport")
    try checks.equal(value.path, "/tmp/aurora", "path")
    try checks.equal(value.formatted, "/tmp/aurora", "format")
  }

  checks.test("home-relative path round-trips") {
    let value = try checks.require(EndpointURL.parse("~/Github/tvm-latest"), "parse home path")
    try checks.equal(value.transport, .local, "transport")
    try checks.equal(value.formatted, "~/Github/tvm-latest", "format")
  }

  checks.test("SSH URL round-trips") {
    let raw = "deploy@example.com:~/Github/tvm-latest"
    let value = try checks.require(EndpointURL.parse(raw), "parse SSH")
    try checks.equal(value.transport, .ssh, "transport")
    try checks.equal(value.user, "deploy", "user")
    try checks.equal(value.host, "example.com", "host")
    try checks.expect(value.port == nil, "port should be nil")
    try checks.equal(value.path, "~/Github/tvm-latest", "path")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("SSH URL with a port round-trips") {
    let raw = "deploy@prod-01.acme.dev:22:/srv/www/aurora"
    let value = try checks.require(EndpointURL.parse(raw), "parse SSH port")
    try checks.equal(value.port, 22, "port")
    try checks.equal(value.path, "/srv/www/aurora", "path")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("Docker URL round-trips") {
    let raw = "docker://root@container/var/www"
    let value = try checks.require(EndpointURL.parse(raw), "parse docker")
    try checks.equal(value.transport, .docker, "transport")
    try checks.equal(value.user, "root", "user")
    try checks.equal(value.host, "container", "host")
    try checks.equal(value.path, "/var/www", "path")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("invalid endpoints are rejected") {
    try checks.expect(EndpointURL.parse("") == nil, "empty value should fail")
    try checks.expect(EndpointURL.parse("<local path>") == nil, "placeholder should fail")
    try checks.expect(EndpointURL.parse("not-a-url") == nil, "plain text should fail")
  }
}
