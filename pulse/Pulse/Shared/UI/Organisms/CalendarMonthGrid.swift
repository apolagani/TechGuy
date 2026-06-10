import SwiftUI

/// Custom month grid with per-category event dots. Hand-rolled instead of
/// UICalendarView so the glass styling, dot colors, and a11y labels stay
/// fully ours.
struct CalendarMonthGrid: View {
    @Binding var displayedMonth: Date
    @Binding var selectedDay: Date?
    var eventsByDay: [Date: [Event]]

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(spacing: DS.Spacing.sm) {
            header
            weekdayRow
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<leadingBlanks, id: \.self) { index in
                    Color.clear
                        .frame(height: 44)
                        .accessibilityHidden(true)
                        .id("blank-\(index)")
                }
                ForEach(daysInMonth, id: \.self) { day in
                    dayCell(day)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Button {
                shift(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(DS.Palette.glassWhite, in: Circle())
            }
            .accessibilityLabel("Previous month")
            Spacer()
            Text(Fmt.monthYear.string(from: displayedMonth))
                .font(DS.Typo.body.weight(.semibold))
                .foregroundStyle(DS.Palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                shift(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DS.Palette.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(DS.Palette.glassWhite, in: Circle())
            }
            .accessibilityLabel("Next month")
        }
    }

    private var weekdayRow: some View {
        HStack {
            ForEach(calendar.veryShortWeekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(DS.Typo.micro)
                    .foregroundStyle(DS.Palette.textTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private func dayCell(_ day: Date) -> some View {
        let events = eventsByDay[day] ?? []
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let isToday = calendar.isDateInToday(day)

        return Button {
            Haptics.selection()
            withAnimation(DS.Spring.standard) {
                selectedDay = isSelected ? nil : day
            }
        } label: {
            VStack(spacing: 3) {
                Text("\(calendar.component(.day, from: day))")
                    .font(DS.Typo.caption.weight(isToday ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(isSelected ? .white : (isToday ? DS.Palette.fblaGold : DS.Palette.textPrimary))
                HStack(spacing: 2) {
                    ForEach(Array(dotCategories(events).prefix(3)), id: \.self) { category in
                        Circle()
                            .fill(DS.categoryColor(category))
                            .frame(width: 4.5, height: 4.5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                        .fill(DS.brandGradient)
                } else if isToday {
                    RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                        .strokeBorder(DS.Palette.fblaGold.opacity(0.6), lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayA11yLabel(day, eventCount: events.count, isToday: isToday))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func dotCategories(_ events: [Event]) -> [EventCategory] {
        var seen = Set<EventCategory>()
        return events.compactMap { seen.insert($0.category).inserted ? $0.category : nil }
    }

    private func dayA11yLabel(_ day: Date, eventCount: Int, isToday: Bool) -> String {
        var label = Fmt.monthDay.string(from: day)
        if isToday { label += ", today" }
        label += eventCount == 1 ? ", 1 event" : ", \(eventCount) events"
        return label
    }

    private func shift(by months: Int) {
        Haptics.tap()
        withAnimation(DS.Spring.standard) {
            displayedMonth = calendar.date(byAdding: .month, value: months, to: displayedMonth) ?? displayedMonth
        }
    }

    private var monthStart: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) ?? displayedMonth
    }

    private var leadingBlanks: Int {
        (calendar.component(.weekday, from: monthStart) - calendar.firstWeekday + 7) % 7
    }

    private var daysInMonth: [Date] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else { return [] }
        return range.compactMap { day in
            calendar.date(byAdding: .day, value: day - 1, to: monthStart)
        }
    }
}
