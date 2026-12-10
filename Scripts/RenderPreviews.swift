// Renders every widget, at real macOS widget sizes, to PNGs so layout can be checked
// without adding widgets to the desktop. Built and run by Scripts/build.sh:
//   swiftc -parse-as-library -D RENDER_PREVIEWS Shared/*.swift Widgets/Widgets.swift Scripts/RenderPreviews.swift
import SwiftUI
import WidgetKit
import AppKit

@main
struct RenderPreviews {
    static let small = CGSize(width: 170, height: 170)
    static let medium = CGSize(width: 364, height: 170)
    static let large = CGSize(width: 364, height: 382)

    @MainActor static func main() {
        let dir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "previews")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        var busyCost = busy(); busyCost.showCost = true
        var previewCost = Snapshot.preview; previewCost.showCost = true
        for (name, snap) in [("busy", busy()), ("busy_cost", busyCost), ("preview", Snapshot.preview),
                             ("preview_cost", previewCost), ("empty", Snapshot.empty)] {
            let e = UsageEntry(date: Date(), snapshot: snap)
            let sheet = VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 20) {
                    tile(WeekView(entry: e, family: .systemLarge), large)
                    VStack(alignment: .leading, spacing: 20) {
                        tile(WeekView(entry: e, family: .systemMedium), medium)
                        HStack(spacing: 24) {
                            tile(WeekView(entry: e, family: .systemSmall), small)
                            tile(TodayView(entry: e, family: .systemSmall), small)
                        }
                    }
                }
                HStack(alignment: .top, spacing: 20) {
                    tile(TodayView(entry: e, family: .systemMedium), medium)
                    tile(NowView(entry: e, family: .systemMedium), medium)
                }
                HStack(alignment: .top, spacing: 20) {
                    tile(NowView(entry: e, family: .systemSmall), small)
                    tile(ClawdWidgetView(entry: e), small)
                }
            }
            .padding(24)
            .background(Color(red: 0.35, green: 0.22, blue: 0.16))   // desert-ish wallpaper stand-in
            write(sheet, dir.appendingPathComponent("sheet_\(name).png"), scale: 2)
            write(tile(WeekView(entry: e, family: .systemLarge), large), dir.appendingPathComponent("week_l_\(name).png"), scale: 3)
        }
        // README screenshots (sample data only), same file names as docs/images.
        let docs = dir.appendingPathComponent("docs")
        try? FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        let p = UsageEntry(date: Date(), snapshot: .preview)
        let shots: [(String, AnyView, CGSize)] = [
            ("now_m", AnyView(NowView(entry: p, family: .systemMedium)), medium),
            ("now_s", AnyView(NowView(entry: p, family: .systemSmall)), small),
            ("today_m", AnyView(TodayView(entry: p, family: .systemMedium)), medium),
            ("today_s", AnyView(TodayView(entry: p, family: .systemSmall)), small),
            ("week_m", AnyView(WeekView(entry: p, family: .systemMedium)), medium),
            ("week_l", AnyView(WeekView(entry: UsageEntry(date: Date(), snapshot: previewCost), family: .systemLarge)), large),
            ("clawd", AnyView(ClawdWidgetView(entry: p)), small),
        ]
        for (name, view, size) in shots {
            write(tile(view, size), docs.appendingPathComponent("\(name).png"), scale: 2)
        }
        print("previews written to \(dir.path)")
    }

    /// One widget: system-like 16pt content margins, midnight background, rounded corners.
    @MainActor static func tile<V: View>(_ v: V, _ size: CGSize) -> some View {
        v.padding(16)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .background(Palette.background(.dark))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .environment(\.colorScheme, .dark)
    }

    @MainActor static func write<V: View>(_ v: V, _ url: URL, scale: CGFloat) {
        let r = ImageRenderer(content: v.environment(\.colorScheme, .dark))
        r.scale = scale
        guard let cg = r.cgImage,
              let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            print("render failed: \(url.lastPathComponent)"); return
        }
        try? png.write(to: url)
    }

    /// Numbers like a heavy real week, plus a long project name, to stress widths.
    static func busy() -> Snapshot {
        var s = Snapshot.preview
        s.week = UsageTotals(input: 410_000, output: 586_000, cacheRead: 129_000_000, cacheWrite: 3_400_000,
                             messages: 950, toolCalls: 925, sessions: 16, activeMinutes: 259, cost: 56.16)
        let w = [20.0, 38.0, 4.0, 52.0, 8.0, 2.0, 6.0]
        for i in 0..<7 { s.days[i].totals = UsageTotals(output: Int(w[i] * 4_000), cacheRead: Int(w[i] * 1_000_000)) }
        s.topProjects = [.init(name: "SOR.github.io", tokens: 55_000_000), .init(name: "dev", tokens: 39_000_000),
                         .init(name: "SOR-iOS", tokens: 38_000_000), .init(name: "airpointer-main-experimental", tokens: 1_300_000)]
        s.today = UsageTotals(input: 9_000, output: 61_000, cacheRead: 18_400_000, cacheWrite: 420_000,
                              messages: 212, toolCalls: 198, sessions: 3, activeMinutes: 96, cost: 7.036)
        return s
    }
}
