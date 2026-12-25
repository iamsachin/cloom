import SwiftUI

/// Minutes recorded per day.
struct SidebarFooter: View {
    let videos: [VideoRecord]

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            activity.padding(16)
        }
    }

    private var activity: some View {
        let activity = RecordingActivity(recordings: videos.map { ($0.createdAt, $0.durationMs) })
        return VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(RecordingActivity.label(ms: activity.totalMs)).font(.title2.bold()).foregroundStyle(Color.primary)
                Text("recorded")
                Spacer()
                Text("4 weeks")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(activity.days) { day in
                    bar(day, highest: activity.highestMs, isToday: day == activity.days.last)
                }
            }
            .frame(height: 40)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(RecordingActivity.label(ms: activity.totalMs)) recorded in the last 4 weeks")
    }

    private func bar(_ day: RecordingActivity.Day, highest: Int64, isToday: Bool) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: 2, topTrailingRadius: 2)
            .fill(Color.accentColor.opacity(isToday ? 1 : 0.5))
            .frame(height: max(2, 40 * CGFloat(day.durationMs) / CGFloat(highest)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .contentShape(Rectangle())
            .help("\(day.date.formatted(.dateTime.weekday().month().day())): \(RecordingActivity.label(ms: day.durationMs))")
    }
}
