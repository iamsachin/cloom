import SwiftUI

/// What the editor's Clean Up menu looks for: silences and filler words.
struct CleanUpSettingsTab: View {
    @AppStorage(UserDefaultsKeys.silenceThresholdDb) private var silenceThresholdDb: Double = -40.0
    @AppStorage(UserDefaultsKeys.silenceMinDurationMs) private var silenceMinDurationMs: Int = 500
    @AppStorage(UserDefaultsKeys.fillerMinConfidence) private var fillerMinConfidence: Double = 0.0

    var body: some View {
        Form {
            Section("Silences") {
                HStack {
                    Text("Threshold")
                    Slider(value: $silenceThresholdDb, in: -60...(-20), step: 1)
                    Text("\(Int(silenceThresholdDb)) dB")
                        .monospacedDigit()
                        .frame(width: 50, alignment: .trailing)
                        .foregroundStyle(silenceThresholdDb != -40 ? Color.accentColor : .secondary)
                        .onTapGesture { silenceThresholdDb = -40 }
                }
                .help("Audio level below which is considered silence (-40 dB default)")

                HStack {
                    Text("Min Duration")
                    Slider(value: Binding(
                        get: { Double(silenceMinDurationMs) },
                        set: { silenceMinDurationMs = Int($0) }
                    ), in: 100...2000, step: 100)
                    Text("\(silenceMinDurationMs) ms")
                        .monospacedDigit()
                        .frame(width: 60, alignment: .trailing)
                        .foregroundStyle(silenceMinDurationMs != 500 ? Color.accentColor : .secondary)
                        .onTapGesture { silenceMinDurationMs = 500 }
                }
                .help("Minimum silence duration to detect (500 ms default)")
            }

            WordTagsSection(
                title: "Filler Words",
                prompt: "Add a word",
                key: UserDefaultsKeys.fillerWordsSingle,
                defaults: defaultFillerWords
            )
            WordTagsSection(
                title: "Filler Phrases",
                prompt: "Add a phrase",
                key: UserDefaultsKeys.fillerWordsPhrases,
                defaults: defaultFillerPhrases
            )
            sensitivitySection
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private var sensitivitySection: some View {
        Section("Filler Word Sensitivity") {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Min Confidence")
                    Slider(value: $fillerMinConfidence, in: 0.0...0.9, step: 0.1)
                    Text(String(format: "%.0f%%", fillerMinConfidence * 100))
                        .monospacedDigit()
                        .frame(width: 40, alignment: .trailing)
                }
                Text("Words with transcription confidence below this threshold are skipped during filler detection. Set to 0% to detect all matches.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
