import SwiftUI

struct EntryForm: View {
    let model: Model
    let original: Entry
    @Stored private var entry: Entry
    @Stored private var problem: Problem?
    @FocusState private var focus: String?

    init(model: Model, entry: Entry) {
        self.model = model
        original = entry
        _entry = Stored(initialValue: entry)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.isNew ? "Add test result" : "Edit test result").font(.system(size: 22, weight: .semibold)).accessibilityAddTraits(.isHeader)
                        Text("\(entry.exam.name). Marks and answer counts for each subject.").note()
                    }
                    Spacer()
                    Button(action: model.close) {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Close")
                }
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Test number or label").font(.system(size: 14, weight: .medium))
                        field("e.g. T-45", $entry.label, "label", "Test number or label")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Test date").font(.system(size: 14, weight: .medium))
                        DatePicker("Test date", selection: $entry.date, in: ...Date(), displayedComponents: .date)
                            .labelsHidden().controlSize(.large).frame(height: 44)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 10) {
                    GridRow {
                        Text("")
                        Text("Marks")
                        Text("Correct")
                        Text("Wrong")
                        Text("Acc.").gridColumnAlignment(.trailing)
                    }
                    .note()
                    ForEach(Array(entry.exam.subjects.enumerated()), id: \.element) { index, subject in
                        GridRow {
                            Text(subject.name).fontWeight(.medium)
                            field("0–\(subject.maximum)", $entry.rows[index].marks, "\(subject.key) marks", "\(subject.name) marks")
                            field("0", $entry.rows[index].correct, "\(subject.key) correct", "\(subject.name) correct")
                            field("0", $entry.rows[index].wrong, "\(subject.key) wrong", "\(subject.name) wrong")
                            Text(percent(entry.rows[index].accuracy)).lineLimit(1).frame(width: 56, alignment: .trailing)
                        }
                    }
                }
                Divider()
                HStack(alignment: .firstTextBaseline) {
                    Text("Total")
                    Spacer()
                    Text("\(entry.total.map { short($0) } ?? "–") / \(entry.exam.maximum)").font(.system(size: 24, weight: .medium))
                }
                Text("Accuracy is correct ÷ (correct + wrong). Marks are entered separately. \(entry.exam.rules)").note()
                Text(problem?.message ?? " ").font(.system(size: 14, weight: .medium)).foregroundColor(.danger).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    if !entry.isNew {
                        Button("Delete") { attempt { try model.delete(entry.id) } }.buttonStyle(Link(color: .danger))
                    }
                    Spacer()
                    Button("Cancel", action: model.close).buttonStyle(Filled(fill: .sunk, text: .ink)).keyboardShortcut(.cancelAction)
                    Button(entry.isNew ? "Save test result" : "Save changes") { save() }.buttonStyle(Filled())
                }
            }
            .padding(28)
        }
        .frame(maxHeight: .infinity)
        .background(Color.surface)
        .onAppear { focus = "label" }
        .onSubmit(save)
        .onChange(of: entry) { model.unsaved = $0 != original }
    }

    private func field(_ hint: String, _ text: Binding<String>, _ id: String, _ name: String) -> some View {
        TextField(name, text: text, prompt: Text(hint))
            .labelsHidden()
            .textFieldStyle(.plain)
            .font(.system(size: 16))
            .focused($focus, equals: id)
            .padding(.horizontal, 12).frame(height: 44)
            .background(Color.white.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(problem?.field == id ? Color.danger : focus == id ? .teal : .control, lineWidth: focus == id || problem?.field == id ? 2 : 1))
            .contentShape(Rectangle())
            .onTapGesture { focus = id }
    }

    private func save() {
        attempt { try model.save(entry) }
    }

    private func attempt(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            problem = error as? Problem
            focus = problem?.field
            if let problem { NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: problem.message, .priority: NSAccessibilityPriorityLevel.high.rawValue]) }
        }
    }
}
