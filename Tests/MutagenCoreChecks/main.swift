import Darwin
import Foundation

let checks = CheckRunner()

print("MutagenCore checks")
checkEndpointURLs(checks)
checkSyncCommands(checks)
checkSessionDecoding(checks)
checkFileBrowser(checks)
checkForwarding(checks)
checkProjects(checks)
checkDuplicatesAndExports(checks)
checkSessionListFiltering(checks)
checkStorageAndPolicies(checks)
checkMenuBarPresentation(checks)
checkUpdates(checks)
checkMutagenInstaller(checks)
MainActor.assumeIsolated {
  checkAppStore(checks)
}

print("")
print("\(checks.passed) passed, \(checks.failed) failed")
exit(checks.failed == 0 ? 0 : 1)
