import Defaults
import LaunchAtLogin
import SwiftUI

struct PreferencesGeneralView: View {
    @ObservedObject private var l10n = L10n.shared
    @Default(.showInMenuBar) private var showInMenuBar: Bool
    @Default(.playSound) private var playSound: Bool
    @Default(.improveListScrollingPerformance) private var improveListScrollingPerformance: Bool
    @Default(.historyRetentionDuration) private var historyRetentionDuration: HistoryRetentionDuration
    @Default(.panelDockEdge) private var panelDockEdge: PanelDockEdge
    @Default(.screenColorOutputFormat) private var screenColorOutputFormat: ColorFormat
    @State private var isConfirmingClearHistory = false
    @State private var isShowingListPerformanceInfo = false

    var body: some View {
        Form {
            Section {
                Picker(l10n["language"], selection: $l10n.language) {
                    Text(l10n["system_language"]).tag("system")
                    Text("English").tag("en")
                    Text("Deutsch").tag("de")
                    Text("日本語").tag("ja")
                    Text("한국어").tag("ko")
                    Text("简体中文").tag("zh")
                }

                LaunchAtLogin.Toggle(l10n["prefs.open_at_login"])

                Toggle(l10n["prefs.show_in_menu_bar"], isOn: $showInMenuBar)

                Toggle(l10n["prefs.sound_effects"], isOn: $playSound)

                HStack {
                    HStack(spacing: 4) {
                        Text(l10n["prefs.improve_list_scrolling_performance"])

                        Button {
                            isShowingListPerformanceInfo = true
                        } label: {
                            Image(systemName: "info.circle")
                                .imageScale(.small)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(l10n["prefs.improve_list_scrolling_performance"])
                        .popover(isPresented: $isShowingListPerformanceInfo, arrowEdge: .bottom) {
                            listPerformanceInfoPopover
                        }
                    }

                    Spacer()

                    Toggle("", isOn: $improveListScrollingPerformance)
                        .labelsHidden()
                }

                Picker(l10n["prefs.color_picker_output_format"], selection: $screenColorOutputFormat) {
                    ForEach(ColorFormat.allCases, id: \.self) { format in
                        Text(format.displayName).tag(format)
                    }
                }
            }

            Section {
                Picker(l10n["prefs.history_retention"], selection: $historyRetentionDuration) {
                    ForEach(HistoryRetentionDuration.allCases, id: \.self) { duration in
                        Text(l10n[duration.displayNameKey])
                            .tag(duration)
                    }
                }
                .pickerStyle(.menu)
            } header: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(l10n["prefs.history"])

                    Text(l10n["prefs.history_retention_desc"])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textCase(nil)
                }
            } footer: {
                HStack {
                    Spacer()

                    Button {
                        isConfirmingClearHistory = true
                    } label: {
                        Text(l10n["prefs.clear_history_button"])
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .formStyle(.grouped)
        .alert(l10n["prefs.clear_history_alert_title"], isPresented: $isConfirmingClearHistory) {
            Button(l10n["prefs.clear_history_confirm"], role: .destructive) {
                clearHistory()
            }

            Button(l10n["general.cancel"], role: .cancel) {}
        } message: {
            Text(l10n["prefs.clear_history_alert_message"])
        }
    }

    private func clearHistory() {
        Task {
            await Services.shared.clipRecordStorageService.eraseHistory()
        }
    }

    private var listPerformanceInfoPopover: some View {
        Text(l10n["prefs.improve_list_scrolling_performance_help"])
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(width: 240, alignment: .leading)
    }
}

private extension ColorFormat {
    var displayName: String {
        switch self {
        case .hex:
            return "HEX"
        case .rgb:
            return "RGB"
        case .hsl:
            return "HSL"
        case .hwb:
            return "HWB"
        case .cmyk:
            return "CMYK"
        case .lab:
            return "Lab"
        case .lch:
            return "LCH"
        case .oklab:
            return "OKLab"
        case .oklch:
            return "OKLCH"
        }
    }
}

private extension HistoryRetentionDuration {
    var displayNameKey: String {
        switch self {
        case .oneDay:
            return "prefs.history_retention_1_day"
        case .oneWeek:
            return "prefs.history_retention_1_week"
        case .oneMonth:
            return "prefs.history_retention_1_month"
        case .oneYear:
            return "prefs.history_retention_1_year"
        case .forever:
            return "prefs.history_retention_forever"
        }
    }
}
