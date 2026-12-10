import Charts
import SwiftUI

enum StatRange: String, CaseIterable, Identifiable {
    case week = "Semana", month = "Mes", all = "Todo"
    var id: String { rawValue }
}

struct StatsView: View {
    @EnvironmentObject var store: SessionStore
    @State private var range: StatRange = .week

    private var filtered: [FocusSession] {
        let cal = Calendar.current
        let from: Date?
        switch range {
        case .week: from = cal.dateInterval(of: .weekOfYear, for: Date())?.start
        case .month: from = cal.dateInterval(of: .month, for: Date())?.start
        case .all: from = nil
        }
        guard let from else { return store.sessions }
        return store.sessions.filter { $0.start >= from }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("", selection: $range) {
                    ForEach(StatRange.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)

                overview
                last7Days
                byTag
            }
            .padding(14)
        }
    }

    // MARK: Resumen

    private var overview: some View {
        let s = filtered
        let total = s.reduce(0) { $0 + $1.seconds }
        let days = Set(s.map { Calendar.current.startOfDay(for: $0.start) }).count
        let completed = s.filter(\.completed)
        let quits = s.filter { !$0.completed }
        let avgSession = s.isEmpty ? 0 : total / Double(s.count)
        let avgQuit = quits.isEmpty ? 0 : quits.reduce(0) { $0 + $1.seconds } / Double(quits.count)

        return Card(title: "Resumen") {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    Stat(value: Fmt.hm(total), label: "Tiempo enfocado")
                    Stat(value: "\(days)", label: "Días con foco")
                    Stat(value: "\(completed.count)", label: "Sesiones")
                }
                GridRow {
                    Stat(value: Fmt.hm(avgSession), label: "Prom. sesión")
                    Stat(value: "\(quits.count)", label: "Abandonos")
                    Stat(value: Fmt.hm(avgQuit), label: "Prom. abandono")
                }
            }
        }
    }

    // MARK: Últimos 7 días

    private struct DayBar: Identifiable {
        let day: Date
        let minutes: Double
        var id: Date { day }
    }

    private var last7Days: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let bars: [DayBar] = (0..<7).reversed().map { offset in
            let day = cal.date(byAdding: .day, value: -offset, to: today)!
            let secs = store.sessions
                .filter { cal.isDate($0.start, inSameDayAs: day) }
                .reduce(0) { $0 + $1.seconds }
            return DayBar(day: day, minutes: secs / 60)
        }

        return Card(title: "Últimos 7 días") {
            Chart(bars) { b in
                BarMark(
                    x: .value("Día", b.day, unit: .day),
                    y: .value("Minutos", b.minutes),
                    width: .ratio(0.55)
                )
                .foregroundStyle(cal.isDateInToday(b.day) ? Phase.focus.accent : Color.primary.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { v in
                    AxisGridLine().foregroundStyle(Color.primary.opacity(0.06))
                    AxisValueLabel { if let m = v.as(Double.self) { Text("\(Int(m))m") } }
                }
            }
            .frame(height: 110)
        }
    }

    // MARK: Por etiqueta

    private struct TagSlice: Identifiable {
        let name: String
        let seconds: Double
        var id: String { name }
    }

    private var byTag: some View {
        let grouped = Dictionary(grouping: filtered, by: \.tag)
            .map { TagSlice(name: $0.key, seconds: $0.value.reduce(0) { $0 + $1.seconds }) }
            .sorted { $0.seconds > $1.seconds }
        let total = grouped.reduce(0) { $0 + $1.seconds }

        return Card(title: "Enfoque por etiqueta") {
            if grouped.isEmpty {
                Text("Aún no hay sesiones en este periodo.\n¡Arranca tu primer pomodoro!")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 16)
            } else {
                ZStack {
                    Chart(Array(grouped.enumerated()), id: \.element.id) { i, slice in
                        SectorMark(
                            angle: .value("Tiempo", slice.seconds),
                            innerRadius: .ratio(0.62),
                            angularInset: 1.5
                        )
                        .cornerRadius(3)
                        .foregroundStyle(shade(i))
                    }
                    VStack(spacing: 0) {
                        Text(String(format: "%.1fh", total / 3600))
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                        Text("total").font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
                .frame(height: 140)
                .padding(.vertical, 4)

                VStack(spacing: 10) {
                    ForEach(Array(grouped.enumerated()), id: \.element.id) { i, slice in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Label(slice.name, systemImage: FocusTag.symbol(for: slice.name))
                                    .font(.system(size: 12, weight: .medium))
                                Spacer()
                                Text(String(format: "%.1fh · %d%%", slice.seconds / 3600, Int((slice.seconds / total * 100).rounded())))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.primary.opacity(0.07))
                                    Capsule().fill(shade(i))
                                        .frame(width: geo.size.width * slice.seconds / total)
                                }
                            }
                            .frame(height: 5)
                        }
                    }
                }
            }
        }
    }

    private func shade(_ i: Int) -> Color {
        i == 0 ? Phase.focus.accent : Color.primary.opacity(max(0.2, 0.8 - Double(i - 1) * 0.14))
    }
}

// MARK: - Componentes

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .tracking(0.5)
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary.opacity(0.035)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.07)))
    }
}

struct Stat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
