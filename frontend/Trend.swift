import Charts
import SwiftUI

struct Trend: View {
    let tests: [TestResult]
    let exam: Exam
    let subject: Subject?
    @Stored private var hovered: String?

    var body: some View {
        let axis = axisValues(tests.map { $0.score(subject).marks }, maximum: subject?.maximum ?? exam.maximum)
        Chart(tests) { test in
            let marks = test.score(subject).marks
            let last = test.id == tests.last?.id
            LineMark(x: .value("Test", test.id), y: .value("Marks", marks))
                .foregroundStyle(Color.teal)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .accessibilityHidden(true)
            PointMark(x: .value("Test", test.id), y: .value("Marks", marks))
                .symbolSize(last ? 120 : 60)
                .foregroundStyle(Color.teal)
                .annotation(position: .top, spacing: 6) {
                    Text(short(marks)).font(.system(size: last ? 18 : 13, weight: last ? .semibold : .medium)).foregroundColor(last ? .teal : .ink)
                }
                .accessibilityLabel(test.label)
                .accessibilityValue("\(short(marks)) marks")
        }
        .chartYScale(domain: axis[0]...axis[axis.count - 1])
        .chartYAxis {
            AxisMarks(position: .leading, values: axis) {
                AxisGridLine().foregroundStyle(Color.line)
                AxisValueLabel().foregroundStyle(Color.muted)
            }
        }
        .chartXAxis {
            AxisMarks { mark in
                AxisValueLabel {
                    if let test = test(mark.as(String.self)) {
                        VStack(spacing: 2) {
                            Text(test.label).foregroundColor(.ink).lineLimit(1).frame(maxWidth: 80)
                            Text(shortDate(test.date)).foregroundColor(.muted)
                        }
                        .font(.system(size: 12))
                    }
                }
            }
        }
        .padding(.top, 24)
        .chartOverlay { chart in
            GeometryReader { space in
                let plot = space[chart.plotAreaFrame]
                Color.clear.contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let point) = phase { hovered = chart.value(atX: point.x - plot.minX) } else { hovered = nil }
                    }
                if let test = test(hovered), let x = chart.position(forX: test.id) {
                    tip(test)
                        .fixedSize()
                        .alignmentGuide(.leading) { x + plot.minX > space.size.width / 2 ? $0.width + 16 - x - plot.minX : -16 - x - plot.minX }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func test(_ id: String?) -> TestResult? {
        tests.first { $0.id == id }
    }

    private func tip(_ test: TestResult) -> some View {
        let score = test.score(subject)
        return VStack(alignment: .leading, spacing: 3) {
            Text("\(test.label), \(shortDate(test.date))").fontWeight(.semibold)
            if subject == nil {
                ForEach(exam.subjects, id: \.self) { Text("\($0.name) \(short(test.score($0).marks))") }
            } else {
                Text("\(score.correct) correct, \(score.wrong) wrong")
            }
            Text("\(percent(score.accuracy)) accuracy")
        }
        .font(.system(size: 13)).foregroundColor(.surface)
        .padding(EdgeInsets(top: 9, leading: 12, bottom: 9, trailing: 12))
        .background(Color.ink, in: RoundedRectangle(cornerRadius: 8))
    }
}
