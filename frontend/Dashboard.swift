import SwiftUI

struct Dashboard: View {
    @ObservedObject var model: Model
    @Stored private var profileOpen = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { space in
            let wide = space.size.width >= 940
            ZStack(alignment: .trailing) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        heading
                        tabs
                        rules
                        if model.loadFailed {
                            Text("Your saved results could not be loaded. Quit PrepTrack and open it again.").foregroundColor(.danger)
                        }
                        cards
                        if wide {
                            HStack(alignment: .top, spacing: 16) {
                                trend.frame(width: (min(space.size.width, 1240) - 80) * 0.655)
                                details
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        } else {
                            trend
                            details
                        }
                        History(model: model, wide: wide)
                    }
                    .padding(EdgeInsets(top: 20, leading: 32, bottom: 56, trailing: 32))
                    .frame(maxWidth: 1240)
                    .frame(maxWidth: .infinity)
                }
                .disabled(model.editing != nil)
                .accessibilityHidden(model.editing != nil)

                if let entry = model.editing {
                    Color.black.opacity(0.34)
                        .onTapGesture { if !model.unsaved { model.close() } }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    EntryForm(model: model, entry: entry)
                        .id(entry.opening)
                        .frame(width: 500)
                        .transition(.move(edge: .trailing))
                }
            }
            .overlay(alignment: .bottom) { toast }
            .animation(still ? nil : .spring(response: 0.4, dampingFraction: 0.9), value: model.editing?.opening)
            .animation(still ? nil : .easeOut(duration: 0.2), value: model.toast)
        }
        .font(.system(size: 15))
        .foregroundColor(.ink)
        .tint(.teal)
        .background(Color.ground)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: Model.photo).resizable().frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 8)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("PrepTrack").font(.system(size: 17, weight: .semibold))
                Text("Your exam performance, clearly tracked.").note()
            }
            Spacer()
            Picker("Exam", selection: $model.exam) {
                ForEach(Exam.all, id: \.self) { Text($0.name).tag($0) }
            }
            .labelsHidden().controlSize(.large).fixedSize()
            Menu {
                Picker("Appearance", selection: $model.look) {
                    ForEach(Look.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: "circle.lefthalf.filled")
            }
            .controlSize(.large).fixedSize().help("Appearance").accessibilityLabel("Appearance")
            Button { profileOpen.toggle() } label: {
                HStack(spacing: 9) {
                    face(32)
                    Text("My Profile").fontWeight(.medium)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $profileOpen, arrowEdge: .bottom) { profile }
        }
    }

    private func face(_ size: CGFloat) -> some View {
        Image(nsImage: model.picture).resizable().frame(width: size, height: size).clipShape(Circle())
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                face(64).accessibilityLabel("Profile picture")
                VStack(alignment: .leading, spacing: 4) {
                    Text("My Profile").font(.system(size: 17, weight: .semibold))
                    Text("Preparation snapshot for this exam").note()
                    Button("Change picture", action: choosePicture).buttonStyle(Link())
                }
            }
            Divider()
            HStack(alignment: .top, spacing: 28) {
                figure("\(Day.streak(Set(model.tests.map(\.date)))) 🔥", "Day streak")
                figure("\(model.tests.count)", "Tests taken")
                figure(model.average(nil).map { short($0, 1) } ?? "–", "Avg. marks")
            }
        }
        .padding(20)
        .foregroundColor(.ink)
        .background(Color.surface)
    }

    private func figure(_ value: String, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 24, weight: .semibold))
            Text(name.uppercased()).font(.system(size: 11)).foregroundColor(.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private func choosePicture() {
        profileOpen = false
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.prompt = "Use Picture"
        if panel.runModal() == .OK, let file = panel.url { model.usePicture(file) }
    }

    private var heading: some View {
        HStack(alignment: .bottom, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(model.exam.name) / \(model.subject?.name ?? "Overview")".uppercased())
                    .font(.system(size: 12, weight: .semibold)).tracking(1.4).foregroundColor(.teal)
                Text(model.subject.map { "\($0.name) performance" } ?? "Performance overview")
                    .font(.system(size: 32, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Text(lead).font(.system(size: 16)).foregroundColor(.muted)
            }
            Spacer()
            Button("+ Add test result", action: model.add).buttonStyle(Filled())
        }
        .padding(.top, 20)
    }

    private var lead: String {
        guard let subject = model.subject else { return "Track your \(model.exam.name) preparation and improvement." }
        guard let best = model.latest.max(by: { $0.score(subject).marks < $1.score(subject).marks }) else {
            return "Track your \(subject.name) marks, accuracy and answer analysis."
        }
        return "Your best recent \(subject.name) score is \(short(best.score(subject).marks)) of \(subject.maximum), in \(best.label)."
    }

    private var tabs: some View {
        HStack(spacing: 8) {
            tab("Overall", nil)
            ForEach(model.exam.subjects, id: \.self) { tab($0.name, $0) }
        }
        .padding(.top, 8)
    }

    private func tab(_ name: String, _ subject: Subject?) -> some View {
        let chosen = model.subject == subject
        return Button {
            model.subject = subject
            model.showAll = false
        } label: {
            Text(name).fontWeight(.medium).foregroundColor(chosen ? .surface : .muted)
                .padding(.horizontal, 16).frame(minHeight: 40)
                .background(chosen ? Color.ink : .surface, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(chosen ? Color.ink : .line))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private var rules: some View {
        Text(model.exam.rules).note()
            .padding(EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.line))
    }

    private var span: String {
        let count = model.latest.count
        return count == 0 || count == Model.window ? "Across latest \(Model.window) tests" : "Across \(plural(count))"
    }

    private var sum: Score {
        model.latest.reduce(Score()) { $0 + $1.score(model.subject) }
    }

    private var cards: some View {
        let latest = model.latest.first?.score(model.subject)
        return HStack(spacing: 16) {
            card("Average marks", "arrow.up.right", model.average(model.subject).map { short($0, 1) }, "\(model.maximum)", span)
            card("Latest score", "smallcircle.filled.circle", latest.map { short($0.marks) }, "\(model.maximum)", change)
            card("Accuracy", "target", sum.accuracy.map { percent($0) }, nil, "Correct ÷ attempted")
            card("Correct / Wrong", "checkmark", latest.map { _ in "\(sum.correct)" }, "\(sum.wrong)", span)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var change: String {
        guard model.latest.count > 1 else { return "Most recent test" }
        let before = model.latest[1]
        let difference = model.latest[0].score(model.subject).marks - before.score(model.subject).marks
        if difference == 0 { return "Same as \(before.label)" }
        return "\(short(abs(difference))) \(difference > 0 ? "more" : "less") than \(before.label)"
    }

    private func card(_ name: String, _ symbol: String, _ value: String?, _ of: String?, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(name).font(.system(size: 14)).foregroundColor(.muted)
                Spacer()
                Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).foregroundColor(.teal)
                    .frame(width: 28, height: 28).background(Color.teal.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityHidden(true)
            }
            (Text(value ?? "–").font(.system(size: 34, weight: .medium))
                + Text(value == nil || of == nil ? "" : " / \(of!)").font(.system(size: 16)).foregroundColor(.muted))
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(detail).note()
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .panel()
        .accessibilityElement(children: .combine)
    }

    private var trend: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                Text("\(model.subject?.name ?? "Overall") marks trend").font(.system(size: 17, weight: .semibold))
                Spacer()
                Text("Marks trend").note()
            }
            Text("Latest \(plural(model.latest.count)) · marks out of \(model.maximum)").note()
            if model.latest.isEmpty {
                VStack(spacing: 6) {
                    Text("No test data yet").font(.system(size: 17, weight: .semibold))
                    Text("Add your first test result to see your performance graph.").foregroundColor(.muted)
                    Button("Add test result", action: model.add).buttonStyle(Filled(fill: .sunk, text: .ink)).padding(.top, 10)
                }
                .frame(maxWidth: .infinity, minHeight: 320)
            } else {
                Trend(tests: model.latest.reversed(), exam: model.exam, subject: model.subject).frame(minHeight: 320).padding(.top, 12)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .panel()
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.subject == nil ? "Module-wise snapshot" : "Answer analysis").font(.system(size: 17, weight: .semibold))
                Text(model.subject == nil ? "Average marks in latest \(Model.window) tests" : "Answers in your latest tests").note()
            }
            if let subject = model.subject {
                let accuracy = sum.accuracy
                bar("Correct", accuracy ?? 0, "\(sum.correct)")
                bar("Wrong", accuracy.map { 1 - $0 } ?? 0, "\(sum.wrong)")
                bar("Accuracy", accuracy ?? 0, percent(accuracy))
                if !model.latest.isEmpty {
                    sheet("Answer sheets by test", model.latest.map { ($0.id, $0.label, $0.score(subject)) })
                }
            } else {
                ForEach(model.exam.subjects, id: \.self) { subject in
                    let average = model.average(subject)
                    bar(subject.name, (average ?? 0) / Double(subject.maximum), (average.map { short($0, 1) } ?? "–") + " / \(subject.maximum)")
                }
                if let test = model.latest.first {
                    sheet("Answer sheet, \(test.label)", model.exam.subjects.map { ($0.key, $0.name, test.score($0)) })
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panel()
    }

    private func bar(_ name: String, _ part: Double, _ value: String) -> some View {
        HStack(spacing: 12) {
            Text(name).frame(width: 78, alignment: .leading)
            GeometryReader { space in
                Capsule().fill(Color.sunk)
                    .overlay(alignment: .leading) { Capsule().fill(Color.teal).frame(width: space.size.width * part) }
            }
            .frame(height: 8)
            Text(value).fontWeight(.medium).lineLimit(1).frame(width: 82, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func sheet(_ title: String, _ rows: [(id: String, name: String, score: Score)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 17, weight: .semibold)).padding(.top, 12)
            ForEach(rows, id: \.id) { row in
                HStack(spacing: 12) {
                    Text(row.name).foregroundColor(.muted).lineLimit(2).frame(width: 78, alignment: .leading)
                    Dots(score: row.score)
                }
                .font(.system(size: 14))
            }
            HStack(spacing: 6) {
                Circle().fill(Color.teal).frame(width: 8, height: 8)
                Text("Correct").padding(.trailing, 10)
                Circle().strokeBorder(Color.control, lineWidth: 1.5).frame(width: 8, height: 8)
                Text("Wrong")
            }
            .note().accessibilityHidden(true)
        }
    }

    @ViewBuilder private var toast: some View {
        if let toast = model.toast {
            HStack(spacing: 16) {
                Text(toast.message)
                if let test = toast.restore {
                    Button("Undo") { model.undo(test) }.buttonStyle(Link(color: .surface))
                }
            }
            .foregroundColor(.surface)
            .padding(.horizontal, 18).frame(minHeight: 48)
            .background(Color.ink, in: RoundedRectangle(cornerRadius: 8))
            .padding(24)
            .transition(.opacity)
        }
    }
}

extension Exam {
    var rules: String {
        "Maximum: \(maximum) marks · Correct: +\(short(correct)) per question · Wrong: −\(short(wrong)) per question · Unattempted: 0"
    }
}

struct Dots: View {
    let score: Score

    var body: some View {
        let count = score.correct + score.wrong
        Canvas { context, size in
            let cell = size.width / 25
            let side = min(8, cell - 1)
            for index in 0..<count {
                let spot = CGRect(x: CGFloat(index % 25) * cell, y: CGFloat(index / 25) * 12 + 2, width: side, height: side)
                if index < score.correct {
                    context.fill(Path(ellipseIn: spot), with: .color(.teal))
                } else {
                    context.stroke(Path(ellipseIn: spot.insetBy(dx: 0.75, dy: 0.75)), with: .color(.control), lineWidth: 1.5)
                }
            }
        }
        .frame(height: CGFloat((max(count, 1) + 24) / 25) * 12)
        .accessibilityElement()
        .accessibilityLabel("\(score.correct) correct, \(score.wrong) wrong")
    }
}

struct History: View {
    @ObservedObject var model: Model
    let wide: Bool

    var body: some View {
        let tests = model.tests
        let subjects = wide && model.subject == nil ? model.exam.subjects : []
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Recent test history").font(.system(size: 17, weight: .semibold))
                    Text(tests.isEmpty ? "Latest attempts for this exam" : "Click Edit to change the name, date, marks or answers, or to delete a test.").note()
                }
                Spacer()
                Text(plural(tests.count)).foregroundColor(.muted)
            }
            .padding(.bottom, 12)
            row(["Date"] + subjects.map(\.name) + ["Marks / \(model.maximum)", "Accuracy", "Correct / wrong"]) { Text("Test") } action: { Color.clear }.note()
            if tests.isEmpty {
                Divider()
                Text("No tests recorded yet. Add your first result.").foregroundColor(.muted).frame(height: 64)
            }
            ForEach(model.showAll ? tests : Array(tests.prefix(6))) { test in
                let score = test.score(model.subject)
                Divider()
                row([shortDate(test.date)] + subjects.map { short(test.score($0).marks) } + [short(score.marks), percent(score.accuracy), "\(score.correct) / \(score.wrong)"]) {
                    Text(test.label).fontWeight(.semibold).lineLimit(1)
                } action: {
                    Button { model.edit(test) } label: {
                        Label("Edit", systemImage: "pencil").frame(minHeight: 44)
                    }
                    .buttonStyle(Link()).accessibilityLabel("Edit \(test.label)")
                }
            }
            if tests.count > 6 {
                Button(model.showAll ? "Show fewer" : "Show all \(tests.count) tests") { model.showAll.toggle() }.buttonStyle(Link()).padding(.top, 12)
            }
        }
        .panel()
    }

    private func row<Name: View, Action: View>(_ cells: [String], @ViewBuilder name: () -> Name, @ViewBuilder action: () -> Action) -> some View {
        HStack(spacing: 8) {
            name().frame(maxWidth: .infinity, alignment: .leading)
            ForEach(cells.indices, id: \.self) { index in
                Text(cells[index]).lineLimit(1).monospacedDigit()
                    .fontWeight(index == cells.count - 3 ? .semibold : .regular)
                    .frame(maxWidth: .infinity, alignment: index == 0 ? .leading : .trailing)
            }
            action().frame(width: 72, height: 44, alignment: .trailing)
        }
        .frame(minHeight: 44)
    }
}
