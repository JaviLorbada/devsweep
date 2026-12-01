import Testing
@testable import DevSweepApp

@Suite("The environment the app's tools run in")
struct LaunchEnvironmentTests {
    @Test
    func `opened from Finder, launchd's PATH gets Homebrew's places after it`() {
        let environment = LaunchEnvironment(["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": "/Users/me"])
        #expect(environment.variables == [
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin",
            "HOME": "/Users/me",
        ])
    }

    @Test
    func `without a PATH, the app gets launchd's and Homebrew's`() {
        #expect(LaunchEnvironment([:]).variables == [
            "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin",
        ])
    }

    @Test
    func `a PATH given on purpose, a terminal's or a test's, is left as it is`() {
        let variables = ["PATH": "/tmp/stubs:/usr/bin:/bin", "HOME": "/Users/me"]
        #expect(LaunchEnvironment(variables).variables == variables)
    }
}
