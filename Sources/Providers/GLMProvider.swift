// GLMProvider.swift
// GLM Coding Plan (z.ai) limits, read from ZaiMeter's status file.
//
// ZaiMeter polls z.ai every two minutes and writes what it saw to
// ~/Library/Application Support/ZaiMeter/status.json. Reading that file keeps
// the z.ai key out of this app: it never reads, stores or sends it. The cost is
// that the numbers stop when ZaiMeter does, so an old file is reported as an error.

import Foundation

struct GLMProvider: SubscriptionProvider {
    let id = ProviderID.glm

    /// Several missed polls, so one slow or failed poll doesn't raise a banner.
    static let staleAfter: TimeInterval = 15 * 60
    private static let maxErrorLength = 120

    var statusFile: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/ZaiMeter/status.json")

    // MARK: - SubscriptionProvider

    func isConfigured() -> Bool {
        FileManager.default.fileExists(atPath: statusFile.path)
    }

    func fetchSnapshot() async -> Result<ProviderSnapshot, ProviderError> {
        do {
            return Self.snapshot(from: try Data(contentsOf: statusFile), now: Date())
        } catch {
            return .failure(.unavailable("Can't read ZaiMeter's status: \(error.localizedDescription)"))
        }
    }

    /// Limits only: GLM calls run through Claude Code, and their logs aren't read here.
    func usageEvents(since date: Date) -> [UsageEvent] { [] }

    func cost(of event: UsageEvent) -> Double { 0 }

    // MARK: - Status file (pure parsing)

    private struct Status: Decodable {
        let plan: String?
        let metrics: [Metric]
        let lastUpdate: String?
        let error: String?

        enum CodingKeys: String, CodingKey {
            case plan, metrics, error
            case lastUpdate = "last_api_update"
        }
    }

    private struct Metric: Decodable {
        let key: String
        let name: String
        let percent: Double
        let resetsAt: String?

        enum CodingKeys: String, CodingKey {
            case key, name, percent
            case resetsAt = "resets_at"
        }
    }

    static func snapshot(from data: Data, now: Date) -> Result<ProviderSnapshot, ProviderError> {
        guard let status = try? JSONDecoder().decode(Status.self, from: data) else {
            return .failure(.decoding("ZaiMeter's status.json"))
        }
        if let error = status.error, !error.isEmpty {
            return .failure(.unavailable("ZaiMeter: \(error.prefix(maxErrorLength))"))
        }
        guard let updated = status.lastUpdate.flatMap(date(from:)) else {
            return .failure(.unavailable("ZaiMeter has no GLM reading yet"))
        }
        guard now.timeIntervalSince(updated) < staleAfter else {
            return .failure(.unavailable("GLM numbers are out of date. Check that ZaiMeter is running."))
        }
        return .success(ProviderSnapshot(provider: .glm, plan: status.plan.map(planName(_:)),
                                         quotas: status.metrics.map(quota(of:)),
                                         credits: nil, fetchedAt: updated))
    }

    private static func quota(of metric: Metric) -> UsageQuota {
        let window = window(key: metric.key, name: metric.name)
        return UsageQuota(label: window.label, icon: window.icon,
                          utilization: min(max(metric.percent, 0), 100),
                          resetsAt: metric.resetsAt.flatMap(date(from:)))
    }

    /// ZaiMeter calls the tools quota "Tools 5h", but its reset date moves by a month.
    static func window(key: String, name: String) -> (label: String, icon: String) {
        switch key {
        case "five_hour": return ("Session (5h)", "bolt.fill")
        case "seven_day": return ("Weekly", "calendar")
        case "tools_5h": return ("Tools (monthly)", "wrench.and.screwdriver")
        default: return (name, "gauge")
        }
    }

    /// "GLM Max" → "Max": the tab already says GLM.
    static func planName(_ plan: String) -> String {
        plan.hasPrefix("GLM ") ? String(plan.dropFirst("GLM ".count)) : plan
    }

    /// ZaiMeter writes microseconds, which the ISO parser may refuse; whole seconds are enough.
    static func date(from string: String) -> Date? {
        ProviderDates.parse(string.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression))
    }
}
