import SwiftUI

struct PaceAndBodyFieldsView: View {
    @Bindable var settings: UserSettings

    @State private var walkSpeedText: String = ""
    @State private var jogSpeedText: String = ""
    @State private var weightText: String = ""
    @State private var heightCmText: String = ""
    @State private var heightFeetText: String = ""
    @State private var heightInchesText: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Walk Speed")
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                Spacer()
                TextField(settings.distanceUnit == .mi ? "e.g. 3.0" : "e.g. 4.8", text: $walkSpeedText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(SZTheme.metricValue(18))
                    .foregroundStyle(SZTheme.textPrimary)
                    .frame(width: 90)
                    .onChange(of: walkSpeedText) { _, newValue in
                        if let val = Double(newValue), val > 0 {
                            settings.walkSpeedKph = settings.distanceUnit.kphFromSpeed(val)
                        } else if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                            settings.walkSpeedKph = nil
                        }
                    }
                Text(settings.distanceUnit.speedUnitLabel)
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
                    .frame(width: 34, alignment: .leading)
            }

            Divider().overlay(SZTheme.border)

            HStack {
                Text("Jog Speed")
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                Spacer()
                TextField(settings.distanceUnit == .mi ? "e.g. 5.0" : "e.g. 8.0", text: $jogSpeedText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(SZTheme.metricValue(18))
                    .foregroundStyle(SZTheme.textPrimary)
                    .frame(width: 90)
                    .onChange(of: jogSpeedText) { _, newValue in
                        if let val = Double(newValue), val > 0 {
                            settings.jogSpeedKph = settings.distanceUnit.kphFromSpeed(val)
                        } else if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                            settings.jogSpeedKph = nil
                        }
                    }
                Text(settings.distanceUnit.speedUnitLabel)
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
                    .frame(width: 34, alignment: .leading)
            }

            Divider().overlay(SZTheme.border)

            HStack {
                Text("Weight")
                    .font(SZTheme.headline())
                    .foregroundStyle(SZTheme.textPrimary)
                Spacer()
                TextField(settings.distanceUnit == .mi ? "e.g. 165" : "e.g. 75", text: $weightText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .font(SZTheme.metricValue(18))
                    .foregroundStyle(SZTheme.textPrimary)
                    .frame(width: 90)
                    .onChange(of: weightText) { _, newValue in
                        if let val = Double(newValue), val > 0 {
                            settings.weightKg = settings.distanceUnit.kgFromWeight(val)
                        } else if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                            settings.weightKg = nil
                        }
                    }
                Text(settings.distanceUnit.weightUnitLabel)
                    .font(SZTheme.body())
                    .foregroundStyle(SZTheme.textSecondary)
                    .frame(width: 34, alignment: .leading)
            }

            Divider().overlay(SZTheme.border)

            if settings.distanceUnit == .mi {
                HStack(spacing: 8) {
                    Text("Height")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    TextField("5", text: $heightFeetText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(SZTheme.metricValue(18))
                        .foregroundStyle(SZTheme.textPrimary)
                        .frame(width: 44)
                        .onChange(of: heightFeetText) { _, _ in
                            updateImperialHeight()
                        }
                    Text("ft")
                        .font(SZTheme.body())
                        .foregroundStyle(SZTheme.textSecondary)
                    TextField("10", text: $heightInchesText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(SZTheme.metricValue(18))
                        .foregroundStyle(SZTheme.textPrimary)
                        .frame(width: 44)
                        .onChange(of: heightInchesText) { _, _ in
                            updateImperialHeight()
                        }
                    Text("in")
                        .font(SZTheme.body())
                        .foregroundStyle(SZTheme.textSecondary)
                        .frame(width: 24, alignment: .leading)
                }
            } else {
                HStack {
                    Text("Height")
                        .font(SZTheme.headline())
                        .foregroundStyle(SZTheme.textPrimary)
                    Spacer()
                    TextField("e.g. 175", text: $heightCmText)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(SZTheme.metricValue(18))
                        .foregroundStyle(SZTheme.textPrimary)
                        .frame(width: 90)
                        .onChange(of: heightCmText) { _, newValue in
                            if let val = Double(newValue), val > 0 {
                                settings.heightCm = val
                            } else if newValue.trimmingCharacters(in: .whitespaces).isEmpty {
                                settings.heightCm = nil
                            }
                        }
                    Text("cm")
                        .font(SZTheme.body())
                        .foregroundStyle(SZTheme.textSecondary)
                        .frame(width: 34, alignment: .leading)
                }
            }
        }
        .onAppear {
            syncFieldsFromSettings()
        }
        .onChange(of: settings.distanceUnitRaw) { _, _ in
            syncFieldsFromSettings()
        }
    }

    private func updateImperialHeight() {
        let trimmedFeet = heightFeetText.trimmingCharacters(in: .whitespaces)
        let trimmedInches = heightInchesText.trimmingCharacters(in: .whitespaces)
        if trimmedFeet.isEmpty && trimmedInches.isEmpty {
            settings.heightCm = nil
            return
        }
        let feet = Int(trimmedFeet) ?? 0
        let inches = Int(trimmedInches) ?? 0
        if feet > 0 || inches > 0 {
            settings.heightCm = DistanceUnit.cm(fromFeet: feet, inches: inches)
        }
    }

    private func syncFieldsFromSettings() {
        let unit = settings.distanceUnit
        if let walkKph = settings.walkSpeedKph, walkKph > 0 {
            walkSpeedText = String(format: "%.1f", unit.speedFromKph(walkKph))
        } else {
            walkSpeedText = ""
        }
        if let jogKph = settings.jogSpeedKph, jogKph > 0 {
            jogSpeedText = String(format: "%.1f", unit.speedFromKph(jogKph))
        } else {
            jogSpeedText = ""
        }
        if let weightKg = settings.weightKg, weightKg > 0 {
            weightText = String(format: "%.0f", unit.weightFromKg(weightKg))
        } else {
            weightText = ""
        }
        if let heightCm = settings.heightCm, heightCm > 0 {
            heightCmText = String(format: "%.0f", heightCm)
            let imperial = DistanceUnit.feetAndInches(fromCm: heightCm)
            heightFeetText = String(imperial.feet)
            heightInchesText = String(imperial.inches)
        } else {
            heightCmText = ""
            heightFeetText = ""
            heightInchesText = ""
        }
    }
}
