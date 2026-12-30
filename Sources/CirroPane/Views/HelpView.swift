import SwiftUI

enum HelpTopicID: String, CaseIterable, Identifiable, Sendable {
    case all
    case featuresAndUsage = "features-and-usage"
    case legalAndLicenses = "legal-and-licenses"
    case privacyAndSecurity = "privacy-and-security"
    case reportAConcern = "report-a-concern"
    case thirdPartyNotices = "third-party-notices"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "All Help Topics"
        case .featuresAndUsage: return "Features and Usage guide"
        case .legalAndLicenses: return "Legal & Licenses"
        case .privacyAndSecurity: return "Privacy & Security"
        case .reportAConcern: return "Report a Concern"
        case .thirdPartyNotices: return "Third Party Notices & Consent"
        }
    }

    static let alphabeticalSections: [HelpTopicID] = [
        .featuresAndUsage,
        .legalAndLicenses,
        .privacyAndSecurity,
        .reportAConcern,
        .thirdPartyNotices,
    ]
}

struct HelpSectionContent: Identifiable, Sendable {
    let topic: HelpTopicID
    let paragraphs: [String]
    var id: String { topic.id }

    static let all: [HelpSectionContent] = [
        HelpSectionContent(
            topic: .featuresAndUsage,
            paragraphs: [
                "CirroPane for macOS updates your Mac's Desktop wallpapers across all connected displays using a static image for each weather state, with zero animations and 18 atmospheric Day/Night presets.",
                "Supported static weather themes cover 9 weather conditions across Day and Night: Clear / Sunny, Partly Cloudy, Overcast / Cloudy, Fog / Mist, Rain / Drizzle, Thunderstorm, Snow, Blizzard / Heavy Snow, and Windy / Gale.",
                "Manual City Sync: Enter any city name (for example, Melbourne) and choose a result. CirroPane polls Open-Meteo on your chosen interval (15, 30, or 60 minutes) and updates the static wallpaper only when the weather state changes.",
                "Opt-In Device Location (GPS): Switch to Device Location (GPS) to review the consent card and grant macOS CoreLocation permission. Coordinates are rounded to 0.01 degrees (~1.1 km) before querying Open-Meteo, and you can disable GPS and clear coordinates in one click.",
                "Settings & Shortcut Mapping: Click the top-right monochrome gear button to hide or unhide Settings, switch Light/Dark/Auto modes, toggle Launch App at Login, or assign custom keyboard shortcuts via Shortcut Mapping (unassigned by default).",
            ]
        ),
        HelpSectionContent(
            topic: .legalAndLicenses,
            paragraphs: [
                "CirroPane source code is licensed under the MIT License.",
                "Trademark Notice: The CirroPane name, monochrome macOS app icon, and static weather wallpaper artwork are reserved by CrispVane Labs and are not licensed for third-party redistribution or clone store listings.",
                "CirroPane is designed to comply with Australian law (Privacy Act 1988 and Australian Consumer Law) and international copyright, privacy, and WCAG 2.2 AA accessibility standards.",
                "Project homepage: https://www.crispvanelabs.com/cirropane",
            ]
        ),
        HelpSectionContent(
            topic: .privacyAndSecurity,
            paragraphs: [
                "Zero Accounts & Zero Telemetry: CirroPane requires no account, collects no analytics, and tracks zero browsing or app activity.",
                "Local-First Persistence: All preferences, custom shortcuts, saved locations, and multi-monitor window positions are stored strictly on your Mac in UserDefaults.",
                "Coarse Location Privacy: Whether using Manual City search or opt-in Device Location (GPS), CirroPane rounds coordinates to 0.01 degrees (~1.1 km) before querying Open-Meteo over HTTPS with ephemeral zero-cookie sessions. CirroPane operates no servers of its own; Open-Meteo receives standard HTTPS metadata including IP address and may retain short-term logs (up to 90 days) under https://open-meteo.com/en/terms.",
                "Public Privacy Policy: https://www.crispvanelabs.com/cirropane/privacy",
            ]
        ),
        HelpSectionContent(
            topic: .reportAConcern,
            paragraphs: [
                "If you discover a bug, accessibility barrier, privacy concern, or security vulnerability in CirroPane for macOS, please report it via our support portal.",
                "Support Portal: https://www.crispvanelabs.com/cirropane/support",
                "Security Response Target: Critical vulnerabilities are acknowledged within 24 hours and targeted for remediation within 72 hours.",
            ]
        ),
        HelpSectionContent(
            topic: .thirdPartyNotices,
            paragraphs: [
                "Weather & Geocoding Data: Weather data by Open-Meteo.com (https://open-meteo.com/), licensed under Creative Commons Attribution 4.0 (CC BY 4.0: https://creativecommons.org/licenses/by/4.0/). The free Open-Meteo API is for non-commercial use under Open-Meteo's terms.",
                "User Consent: Network requests to Open-Meteo occur only after you search for a city or explicitly opt in to Device Location (GPS). Scheduled polling stops automatically when CirroPane is paused or locked to a manual wallpaper.",
                "Zero Third-Party Runtime Dependencies: Built with native Apple SwiftUI, AppKit, CoreLocation, and ServiceManagement frameworks only; all 18 static wallpapers and the monochrome icon are original zero-EXIF PNG/.icns assets.",
            ]
        ),
    ]
}

struct HelpView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var store: AppSettingsStore

    @State private var searchQuery = ""
    @FocusState private var searchFieldFocused: Bool

    private var palette: MonochromePalette { MonochromePalette(colorScheme: colorScheme) }

    private var matchingSections: [HelpSectionContent] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let matcher = BooleanSearchEngine.compileMatcher(for: trimmed)

        return HelpSectionContent.all.filter { section in
            if trimmed.isEmpty && store.selectedHelpTopic != .all && section.topic != store.selectedHelpTopic {
                return false
            }
            return matcher(HelpDocument(
                id: section.topic.id,
                title: section.topic.title,
                body: section.paragraphs.joined(separator: "\n")
            ))
        }
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 16) {
                headerBar
                searchCard
                topicButtons
                resultsSection
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(palette.background)
        .foregroundStyle(palette.foreground)
        .background(WindowFramePersistenceBridge(store: store, windowKey: "help"))
        .onChange(of: store.focusHelpSearchToken) { _, _ in
            searchFieldFocused = true
        }
        .onAppear {
            if store.selectedHelpTopic == .all {
                searchFieldFocused = true
            }
        }
    }

    private var headerBar: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("CirroPane Help")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("Search documentation or select an alphabetical Help topic below.")
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)
        }
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(palette.border)
                .frame(height: 2)
        }
    }

    private var searchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Search Help")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(palette.foreground)

            HStack(spacing: 10) {
                ZStack(alignment: .leading) {
                    if searchQuery.isEmpty {
                        Text("Search Help (e.g. \"static image\" OR gps NOT blizzard, weath*, section:privacy)")
                            .font(.system(size: 16))
                            .foregroundStyle(palette.foreground)
                            .padding(.horizontal, 12)
                            .allowsHitTesting(false)
                    }
                    TextField("", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 16))
                        .foregroundStyle(palette.foreground)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .focused($searchFieldFocused)
                        .onChange(of: searchQuery) { _, newValue in
                            if !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                store.selectedHelpTopic = .all
                            }
                        }
                }
                .background(palette.background)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.border, lineWidth: 2)
                )

                Button("Clear") {
                    searchQuery = ""
                    store.selectedHelpTopic = .all
                    searchFieldFocused = true
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: false))
            }

            Text(statusText)
                .font(.system(size: 16))
                .foregroundStyle(palette.foreground)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(palette.border, lineWidth: 2)
        )
    }

    private var statusText: String {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            let count = matchingSections.count
            return "Showing \(count) matching Help topic\(count == 1 ? "" : "s") for: \(trimmed)"
        }
        if store.selectedHelpTopic == .all {
            return "Showing all 5 Help topics (alphabetical). Supports AND, OR, NOT, -term, (...), \"exact phrase\", *, ?, NEAR/n, and section:<name>."
        }
        return "Viewing: \(store.selectedHelpTopic.title)"
    }

    private var topicButtons: some View {
        let allTopics = [HelpTopicID.all] + HelpTopicID.alphabeticalSections
        return LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 220), spacing: 8)],
            alignment: .leading,
            spacing: 8
        ) {
            ForEach(allTopics) { topic in
                let isSelected = store.selectedHelpTopic == topic
                Button(tickPrefixed(topic.title, isSelected: isSelected)) {
                    searchQuery = ""
                    store.selectedHelpTopic = topic
                }
                .buttonStyle(MonochromeButtonStyle(isSelected: isSelected, fillWidth: true))
            }
        }
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if matchingSections.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No matching Help topics")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(palette.foreground)
                    Text("Try broadening your search with OR, truncation (*), or click Clear to view all Help topics.")
                        .font(.system(size: 16))
                        .foregroundStyle(palette.foreground)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.border, lineWidth: 2)
                )
            } else {
                ForEach(matchingSections) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.topic.title)
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(palette.foreground)
                        ForEach(section.paragraphs, id: \.self) { para in
                            Text(para)
                                .font(.system(size: 16))
                                .foregroundStyle(palette.foreground)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(palette.border, lineWidth: 2)
                    )
                }
            }
        }
    }
}
