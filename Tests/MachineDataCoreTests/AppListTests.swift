import Testing
@testable import MachineDataCore

@Suite("given the system's list of running programs")
struct GivenAProgramList {
    static let listing = """
        1   4:09.50  41056 /sbin/launchd
      627   0:00.22   8192 /System/Library/CoreServices/Software Update.app/Contents/Resources/suhelperd
     9001  61:02.50 204800 /Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Helpers/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)
     9002 1:00:01.00   1024 -zsh
    not a program line
    """

    @Suite("when it is read")
    struct WhenItIsRead {
        let programs = AppList.samples(fromProgramList: GivenAProgramList.listing)

        @Test("then each program has its number, processor time, memory and path")
        func fields() {
            #expect(programs.first == ProgramSample(id: 1, processorSeconds: 249.5, memoryBytes: 41056 * 1024, path: "/sbin/launchd"))
        }

        @Test("then a path with spaces in it is kept whole")
        func pathWithSpaces() {
            #expect(programs[1].path == "/System/Library/CoreServices/Software Update.app/Contents/Resources/suhelperd")
        }

        @Test("then processor time written with hours is understood")
        func hours() {
            #expect(programs[3].processorSeconds == 3601)
        }

        @Test("then a line that is not a program is skipped")
        func skipsOtherLines() {
            #expect(programs.count == 4)
        }
    }

    @Suite("when each program is matched to its app")
    struct WhenMatchedToApps {
        @Test("then a helper buried inside an app takes the outer app's name")
        func helper() {
            let path = "/Applications/Google Chrome.app/Contents/Frameworks/Helpers/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)"
            #expect(AppList.appName(forPath: path) == "Google Chrome")
        }

        @Test("then a program outside any app keeps its own name")
        func plainProgram() {
            #expect(AppList.appName(forPath: "/opt/homebrew/bin/node") == "node")
        }

        @Test("then a login shell loses its leading dash")
        func loginShell() {
            #expect(AppList.appName(forPath: "-zsh") == "zsh")
        }

        @Test("then a name written like a web address backwards becomes its last word, spaced out")
        func backwardsAddress() {
            let path = "/System/Library/Frameworks/Virtualization.framework/Versions/A/XPCServices/com.apple.Virtualization.VirtualMachine.xpc/Contents/MacOS/com.apple.Virtualization.VirtualMachine"
            #expect(AppList.appName(forPath: path) == "Virtual Machine")
            #expect(AppList.appName(forPath: "/System/Library/Frameworks/WebKit.framework/com.apple.WebKit.WebContent") == "Web Content")
        }

        @Test("then a name with dots that is not such an address is left alone")
        func otherDottedNames() {
            #expect(AppList.appName(forPath: "/usr/local/bin/python3.12") == "python3.12")
            #expect(AppList.appName(forPath: "/opt/tools/next-server (v15.5.28)") == "next-server (v15.5.28)")
        }

        @Test("then the parts of macOS with unhelpful names take the names people know", arguments: [
            ("/System/Library/Frameworks/CoreServices.framework/Support/mdworker_shared", "Spotlight"),
            ("/System/Library/Frameworks/CoreServices.framework/Support/mds_stores", "Spotlight"),
            ("kernel_task", "macOS kernel"),
        ])
        func knownParts(path: String, name: String) {
            #expect(AppList.appName(forPath: path) == name)
        }
    }
}

@Suite("given two readings of the running programs four seconds apart")
struct GivenTwoProgramReadings {
    static let earlier: [Int32: ProgramSample] = [
        10: ProgramSample(id: 10, processorSeconds: 100, memoryBytes: 1_000, path: "/Applications/Xcode.app/Contents/MacOS/Xcode"),
        11: ProgramSample(id: 11, processorSeconds: 20, memoryBytes: 500, path: "/opt/homebrew/bin/node"),
        12: ProgramSample(id: 12, processorSeconds: 900, memoryBytes: 300, path: "/usr/bin/old"),
    ]
    static let later = [
        ProgramSample(id: 10, processorSeconds: 108, memoryBytes: 2_000, path: "/Applications/Xcode.app/Contents/MacOS/Xcode"),
        ProgramSample(id: 13, processorSeconds: 12, memoryBytes: 4_000, path: "/Applications/Xcode.app/Contents/Developer/usr/bin/swift-frontend"),
        ProgramSample(id: 11, processorSeconds: 22, memoryBytes: 600, path: "/opt/homebrew/bin/node"),
        ProgramSample(id: 12, processorSeconds: 2, memoryBytes: 100, path: "/usr/bin/new"),
    ]

    @Suite("when each app's use is worked out")
    struct WhenUseIsWorkedOut {
        let apps = AppList.usage(from: GivenTwoProgramReadings.earlier, to: GivenTwoProgramReadings.later, over: 4)

        @Test("then an app's programs are added together, and one that started since counts in full")
        func addsProgramsTogether() {
            #expect(apps.first == AppUsage(name: "Xcode", cores: 5, memoryBytes: 6_000))
        }

        @Test("then a program still running counts only the processor time it used since")
        func countsOnlyTheDifference() {
            #expect(apps.first { $0.name == "node" } == AppUsage(name: "node", cores: 0.5, memoryBytes: 600))
        }

        @Test("then a program number handed to a different program counts as newly started")
        func reusedNumber() {
            #expect(apps.first { $0.name == "new" } == AppUsage(name: "new", cores: 0.5, memoryBytes: 100))
        }

        @Test("then the apps are listed busiest first, by name where equal")
        func busiestFirst() {
            #expect(apps.map(\.name) == ["Xcode", "new", "node"])
        }
    }
}
