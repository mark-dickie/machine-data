import Testing
@testable import MachineDataCore

private func row(_ part: Part, level: Double = 0.5, brief: String, strain: StrainLevel = .calm) -> PartRow {
    PartRow(part: part, strain: strain, strainWords: nil, level: level, reading: brief, brief: brief, figure: brief, figureNote: "", facts: [])
}

private let rows = [
    row(.processor, level: 0.23, brief: "23%"),
    row(.graphics, level: 0.05, brief: "5%"),
    row(.memory, level: 0.61, brief: "61%"),
    row(.storage, level: 0.22, brief: "22%"),
    row(.network, brief: "2.4 MB/s"),
    row(.power, brief: "41 W"),
    row(.heat, brief: "74°"),
]

/// A stand-in for the drawn width: 10 points a part.
private func width(_ form: ReadoutForm) -> Double {
    Double(form.parts.count) * 10
}

@Suite("given the menu bar as it is first installed")
struct GivenTheMenuBarAsFirstInstalled {
    @Suite("when its bars are drawn")
    struct WhenItsBarsAreDrawn {
        let items = ReadoutContent.items(for: ReadoutFit.form(for: .standard, room: nil, width: width), rows: rows)

        @Test("then each bar says what it is for, in a word")
        func saysWhatFor() {
            #expect(items.map(\.name) == ["Processor", "Memory"])
        }

        @Test("then each bar says how much it reads, as a number")
        func saysHowMuch() {
            #expect(items.map(\.number) == ["23%", "61%"])
        }
    }
}

@Suite("given all seven parts chosen for the menu bar")
struct GivenAllSevenChosen {
    @Suite("when its bars are drawn")
    struct WhenItsBarsAreDrawn {
        let items = ReadoutContent.items(for: ReadoutForm(parts: Part.allCases, showsNumbers: true), rows: rows)

        @Test("then every one carries its own name, its level and its number")
        func everyOneIsNamedAndNumbered() {
            #expect(items == [
                ReadoutItem(part: .processor, name: "Processor", level: 0.23, number: "23%", strain: .calm),
                ReadoutItem(part: .graphics, name: "Graphics", level: 0.05, number: "5%", strain: .calm),
                ReadoutItem(part: .memory, name: "Memory", level: 0.61, number: "61%", strain: .calm),
                ReadoutItem(part: .storage, name: "Storage", level: 0.22, number: "22%", strain: .calm),
                ReadoutItem(part: .network, name: "Network", level: 0.5, number: "2.4 MB/s", strain: .calm),
                ReadoutItem(part: .power, name: "Power", level: 0.5, number: "41 W", strain: .calm),
                ReadoutItem(part: .heat, name: "Heat", level: 0.5, number: "74°", strain: .calm),
            ])
        }
    }
}

@Suite("given a choice of what the menu bar shows")
struct GivenAReadoutChoice {
    @Suite("when nothing has been chosen yet")
    struct WhenNothingChosen {
        @Test("then it shows processor and memory, each with its number")
        func standard() {
            #expect(ReadoutChoice.standard.parts == [.processor, .memory])
            #expect(ReadoutChoice.standard.showsNumbers)
            #expect(ReadoutChoice(storedNames: nil, showsNumbers: nil) == .standard)
        }
    }

    @Suite("when parts are given out of order, twice over, or not at all")
    struct WhenGivenUntidily {
        @Test("then they are kept once each in the panel's order")
        func tidied() {
            #expect(ReadoutChoice(parts: [.heat, .processor, .heat, .memory], showsNumbers: true).parts == [.processor, .memory, .heat])
        }

        @Test("then an empty choice falls back to processor and memory")
        func neverEmpty() {
            #expect(ReadoutChoice(parts: [], showsNumbers: true).parts == [.processor, .memory])
        }
    }

    @Suite("when a part is switched on or off")
    struct WhenSwitched {
        @Test("then switching one on puts it in its place in the panel's order")
        func on() {
            var choice = ReadoutChoice.standard
            choice.set(.graphics, shown: true)
            choice.set(.heat, shown: true)
            #expect(choice.parts == [.processor, .graphics, .memory, .heat])
            #expect(choice.shows(.heat))
        }

        @Test("then switching one off removes it and keeps the numbers setting")
        func off() {
            var choice = ReadoutChoice(parts: [.processor, .memory, .heat], showsNumbers: false)
            choice.set(.memory, shown: false)
            #expect(choice.parts == [.processor, .heat])
            #expect(!choice.shows(.memory))
            #expect(!choice.showsNumbers)
        }

        @Test("then the last one left cannot be switched off")
        func keepsOne() {
            var choice = ReadoutChoice(parts: [.heat], showsNumbers: true)
            #expect(!choice.canHide(.heat))
            choice.set(.heat, shown: false)
            #expect(choice.parts == [.heat])
        }

        @Test("then any one of several can be switched off")
        func canHideAmongSeveral() {
            let choice = ReadoutChoice.standard
            #expect(choice.canHide(.processor))
            #expect(choice.canHide(.memory))
        }
    }

    @Suite("when it is saved and read back")
    struct WhenSavedAndReadBack {
        @Test("then the same choice comes back, numbers switched off included")
        func roundTrip() {
            let choice = ReadoutChoice(parts: [.graphics, .network, .heat], showsNumbers: false)
            #expect(choice.storedNames == ["graphics", "network", "heat"])
            #expect(ReadoutChoice(storedNames: choice.storedNames, showsNumbers: false) == choice)
        }

        @Test("then numbers show when nothing was ever saved about them")
        func numbersByDefault() {
            #expect(ReadoutChoice(storedNames: ["heat"], showsNumbers: nil).showsNumbers)
        }

        @Test("then names it does not know are ignored, and nothing known falls back to processor and memory")
        func unknownNames() {
            #expect(ReadoutChoice(storedNames: ["fans", "heat"], showsNumbers: true).parts == [.heat])
            #expect(ReadoutChoice(storedNames: ["fans"], showsNumbers: true).parts == [.processor, .memory])
        }
    }
}

@Suite("given a choice and the room beside the camera cut-out")
struct GivenAChoiceAndTheRoom {
    static let choice = ReadoutChoice(parts: [.processor, .memory, .network, .heat], showsNumbers: true)

    @Suite("when every way of drawing it is listed")
    struct WhenFormsAreListed {
        @Test("then they run from the whole choice to one part fewer each time, the last going first")
        func ladder() {
            #expect(ReadoutFit.forms(for: GivenAChoiceAndTheRoom.choice).map(\.parts) == [
                [.processor, .memory, .network, .heat],
                [.processor, .memory, .network],
                [.processor, .memory],
                [.processor],
            ])
        }

        @Test("then every one keeps the numbers as chosen, so a bar is never left without its number for want of room")
        func keepsNumbers() {
            let off = ReadoutChoice(parts: [.processor, .memory], showsNumbers: false)
            let chosenOn = ReadoutFit.forms(for: GivenAChoiceAndTheRoom.choice).map(\.showsNumbers)
            let chosenOff = ReadoutFit.forms(for: off).map(\.showsNumbers)
            #expect(chosenOn == [true, true, true, true])
            #expect(chosenOff == [false, false])
        }
    }

    @Suite("when the form that fits is picked")
    struct WhenAFormIsPicked {
        @Test("then with no cut-out there is no limit and the whole choice shows")
        func noLimit() {
            let form = ReadoutFit.form(for: GivenAChoiceAndTheRoom.choice, room: nil, width: width)
            #expect(form == ReadoutForm(parts: [.processor, .memory, .network, .heat], showsNumbers: true))
        }

        @Test("then the fullest form no wider than the room is used", arguments: [
            (40.0, 4), (39.0, 3), (25.0, 2), (10.0, 1),
        ])
        func fits(room: Double, parts: Int) {
            #expect(ReadoutFit.form(for: GivenAChoiceAndTheRoom.choice, room: room, width: width).parts.count == parts)
        }

        @Test("then when nothing fits the first part alone is shown, with its number, so there is still something to click")
        func nothingFits() {
            let form = ReadoutFit.form(for: GivenAChoiceAndTheRoom.choice, room: 0, width: width)
            #expect(form == ReadoutForm(parts: [.processor], showsNumbers: true))
        }
    }

    @Suite("when something has been left out for want of room")
    struct WhenSomethingIsLeftOut {
        let choice = GivenAChoiceAndTheRoom.choice

        @Test("then nothing is said while the whole choice shows")
        func nothingLeftOut() {
            #expect(ReadoutFit.note(for: choice, showing: ReadoutForm(parts: choice.parts, showsNumbers: true)) == nil)
        }

        @Test("then missing parts are counted")
        func partsLeftOut() {
            #expect(ReadoutFit.note(for: choice, showing: ReadoutForm(parts: [.processor, .memory], showsNumbers: true)) == "Only the first 2 fit in the menu bar right now.")
            #expect(ReadoutFit.note(for: choice, showing: ReadoutForm(parts: [.processor], showsNumbers: true)) == "Only the first fits in the menu bar right now.")
        }
    }
}

@Suite("given a form and the panel's rows")
struct GivenAFormAndRows {
    @Suite("when the menu bar's items are made")
    struct WhenItemsAreMade {
        @Test("then with numbers switched off a bar still carries its name")
        func numbersOff() {
            let items = ReadoutContent.items(for: ReadoutForm(parts: [.processor, .heat], showsNumbers: false), rows: rows)
            #expect(items == [
                ReadoutItem(part: .processor, name: "Processor", level: 0.23, number: nil, strain: .calm),
                ReadoutItem(part: .heat, name: "Heat", level: 0.5, number: nil, strain: .calm),
            ])
        }

        @Test("then a straining part carries its strain")
        func strain() {
            let hot = [row(.heat, brief: "99°", strain: .workingHard)]
            #expect(ReadoutContent.items(for: ReadoutForm(parts: [.heat], showsNumbers: true), rows: hot).first?.strain == .workingHard)
        }

        @Test("then a part the Mac has not reported yet draws an empty bar and a dash")
        func notReported() {
            let items = ReadoutContent.items(for: ReadoutForm(parts: [.graphics], showsNumbers: true), rows: [])
            #expect(items == [ReadoutItem(part: .graphics, name: "Graphics", level: 0, number: "–", strain: .calm)])
        }
    }

    @Suite("when a part that is not drawn is straining")
    struct WhenStrainIsElsewhere {
        let strained = [
            row(.processor, brief: "23%"),
            row(.storage, brief: "96%", strain: .atLimit),
            row(.heat, brief: "99°", strain: .workingHard),
        ]

        @Test("then the worst of them is reported, for the dot")
        func worstElsewhere() {
            #expect(ReadoutContent.strainElsewhere(than: ReadoutForm(parts: [.processor], showsNumbers: true), rows: strained) == .atLimit)
        }

        @Test("then strain in a part that is drawn does not count")
        func drawnDoesNotCount() {
            let form = ReadoutForm(parts: [.processor, .storage], showsNumbers: true)
            #expect(ReadoutContent.strainElsewhere(than: form, rows: strained) == .workingHard)
            #expect(ReadoutContent.strainElsewhere(than: ReadoutForm(parts: [.processor, .storage, .heat], showsNumbers: true), rows: strained) == .calm)
        }
    }

    @Suite("when the readout is put into words")
    struct WhenPutIntoWords {
        @Test("then every chosen reading is named, the first with a capital")
        func words() {
            let choice = ReadoutChoice(parts: [.processor, .memory, .heat], showsNumbers: true)
            #expect(ReadoutContent.words(for: choice, rows: rows) == "Processor 23%, memory 61%, heat 74°")
        }

        @Test("then a part with no reading yet is left out")
        func withoutRows() {
            #expect(ReadoutContent.words(for: .standard, rows: [row(.memory, brief: "61%")]) == "Memory 61%")
            #expect(ReadoutContent.words(for: .standard, rows: []) == "")
        }
    }
}

@Suite("given a screen with a camera cut-out that ends 935 points across")
struct GivenAScreenWithACutOut {
    private static func position(left: Double, right: Double, showing: Double) -> ReadoutRoom.Position {
        ReadoutRoom.Position(leftEdge: left, rightEdge: right, padding: 16, widthShowing: showing)
    }

    @Suite("when the readout sits clear of the cut-out")
    struct WhenClear {
        @Test("then it may grow leftwards as far as the cut-out, less its 16 points of padding and a 6 point margin")
        func room() {
            var room = ReadoutRoom()
            let allowed = room.width(for: position(left: 1369, right: 1398, showing: 13), cutOutEnd: 935)
            #expect(allowed == 441)
        }

        @Test("then a readout hard against the cut-out is allowed no width, never less")
        func noRoom() {
            var room = ReadoutRoom()
            #expect(room.width(for: position(left: 936, right: 950, showing: 13), cutOutEnd: 935) == 0)
        }
    }

    @Suite("when macOS has not placed the readout yet")
    struct WhenNotPlaced {
        @Test("then it is allowed no width, so it starts at its barest")
        func startsBare() {
            var room = ReadoutRoom()
            #expect(room.width(for: nil, cutOutEnd: 935) == 0)
        }
    }

    @Suite("when macOS has pushed the readout behind the cut-out")
    struct WhenPushedBehind {
        @Test("then the width that was showing is ruled out, measured from where the readout last sat in view")
        func stepsDown() {
            var room = ReadoutRoom()
            _ = room.width(for: position(left: 1369, right: 1398, showing: 13), cutOutEnd: 935)
            let allowed = room.width(for: position(left: 854, right: 1154, showing: 284), cutOutEnd: 935)
            #expect(allowed == 283)
        }

        @Test("then each narrower width that is still hidden is ruled out in turn")
        func keepsSteppingDown() {
            var room = ReadoutRoom()
            _ = room.width(for: position(left: 1369, right: 1398, showing: 13), cutOutEnd: 935)
            _ = room.width(for: position(left: 854, right: 1154, showing: 284), cutOutEnd: 935)
            #expect(room.width(for: position(left: 854, right: 1054, showing: 184), cutOutEnd: 935) == 183)
        }

        @Test("then it stays ruled out once back in view, so the readout does not flick between two widths")
        func staysRuledOut() {
            var room = ReadoutRoom()
            _ = room.width(for: position(left: 1369, right: 1398, showing: 13), cutOutEnd: 935)
            _ = room.width(for: position(left: 854, right: 1154, showing: 284), cutOutEnd: 935)
            #expect(room.width(for: position(left: 1298, right: 1398, showing: 84), cutOutEnd: 935) == 283)
        }

        @Test("then with no earlier sighting it is allowed no width")
        func neverSeen() {
            var room = ReadoutRoom()
            #expect(room.width(for: position(left: 854, right: 1154, showing: 284), cutOutEnd: 935) == 0)
        }
    }

    @Suite("when something around the readout changes")
    struct WhenSurroundingsChange {
        @Test("then widths ruled out before may be tried again")
        func triesAgain() {
            var room = ReadoutRoom()
            _ = room.width(for: position(left: 1369, right: 1398, showing: 13), cutOutEnd: 935)
            _ = room.width(for: position(left: 854, right: 1154, showing: 284), cutOutEnd: 935)
            room.surroundingsChanged()
            #expect(room.width(for: position(left: 1298, right: 1398, showing: 84), cutOutEnd: 935) == 441)
        }
    }

    @Suite("when the readout moves to a screen with no cut-out")
    struct WhenThereIsNoCutOut {
        @Test("then there is no limit, and what was learnt on the other screen is forgotten")
        func noLimit() {
            var room = ReadoutRoom()
            _ = room.width(for: position(left: 1369, right: 1398, showing: 13), cutOutEnd: 935)
            _ = room.width(for: position(left: 854, right: 1154, showing: 284), cutOutEnd: 935)
            #expect(room.width(for: position(left: 1000, right: 1400, showing: 384), cutOutEnd: nil) == nil)
            #expect(room.width(for: nil, cutOutEnd: 935) == 0)
            #expect(room.width(for: position(left: 1298, right: 1398, showing: 84), cutOutEnd: 935) == 441)
        }
    }
}
