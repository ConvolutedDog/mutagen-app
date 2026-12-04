import Foundation
import MutagenCore

func checkMenuBarPresentation(_ checks: CheckRunner) {
  checks.test("menu bar daemon and data-source labels match the sidebar") {
    try checks.equal(
      MenuBarPresentation.daemonTitle(running: true), "Daemon running", "running title")
    try checks.equal(
      MenuBarPresentation.daemonSymbol(running: true), "checkmark.circle.fill", "running symbol")
    try checks.equal(
      MenuBarPresentation.daemonSymbol(running: false), "xmark.circle.fill", "stopped symbol")

    try checks.equal(
      MenuBarPresentation.dataSourceTitle(
        isPreviewData: false, isLive: true, isDemoProfile: false, isIsolatedDaemon: false),
      "Live data", "live title")
    try checks.equal(
      MenuBarPresentation.dataSourceSymbol(
        isPreviewData: false, isLive: true, isDemoProfile: false, isIsolatedDaemon: false),
      "dot.radiowaves.left.and.right", "live signal symbol")
    try checks.equal(
      MenuBarPresentation.dataSourceTitle(
        isPreviewData: false, isLive: true, isDemoProfile: true, isIsolatedDaemon: false),
      "Demo data", "demo title")
    try checks.equal(
      MenuBarPresentation.dataSourceSymbol(
        isPreviewData: true, isLive: true, isDemoProfile: false, isIsolatedDaemon: false),
      "shippingbox.fill", "sample symbol")
  }

  checks.test("menu bar resource summary uses plural rules") {
    try checks.equal(
      MenuBarPresentation.resourceSummary(sessionCount: 1, portCount: 0, projectCount: 2),
      "1 session · 0 ports · 2 projects",
      "summary")
  }

  checks.test("menu bar sync and forward symbols cover paused and healthy states") {
    try checks.equal(
      MenuBarPresentation.syncSymbol(paused: true, status: .watching),
      "pause.circle.fill", "paused sync")
    try checks.equal(
      MenuBarPresentation.syncSymbol(paused: false, status: .watching),
      "eye.circle.fill", "watching sync")
    try checks.equal(
      MenuBarPresentation.syncStatusLabel(paused: false, status: .watching),
      "Watching", "watching label")
    try checks.equal(
      MenuBarPresentation.forwardSymbol(paused: false, status: .forwarding),
      "arrow.left.arrow.right.circle.fill", "forwarding")
    try checks.equal(
      MenuBarPresentation.projectSymbol(isRunning: true),
      "play.circle.fill", "running project")
    try checks.equal(
      MenuBarPresentation.sessionRowTitle(name: "website", statusLabel: "Watching"),
      "website — Watching", "row title")
  }
}
