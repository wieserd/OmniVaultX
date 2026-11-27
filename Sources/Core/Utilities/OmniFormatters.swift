import Foundation

/// Thread-safe, zero-churn shared date and byte formatters with explicit English locales.
public enum OmniFormatters {
    private static let lock = NSLock()
    private static let enUSLocale = Locale(identifier: "en_US")
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private static let shortMonthDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = enUSLocale
        df.dateFormat = "MMM d"
        return df
    }()

    private static let mediumDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = enUSLocale
        df.dateFormat = "MMM d, yyyy"
        return df
    }()

    private static let weekdayShortDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = enUSLocale
        df.dateFormat = "EEE M/d"
        return df
    }()

    private static let mediumDateTimeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = enUSLocale
        df.dateFormat = "MMM d, yyyy · HH:mm"
        return df
    }()

    private static let backupTimestampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = posixLocale
        df.timeZone = TimeZone.current
        df.dateFormat = "yyyyMMdd_HHmmss_SSS"
        return df
    }()

    public static func shortMonthDay(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return shortMonthDayFormatter.string(from: date)
    }

    public static func mediumDate(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return mediumDateFormatter.string(from: date)
    }

    public static func weekdayShortDate(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return weekdayShortDateFormatter.string(from: date)
    }

    public static func mediumDateTime(_ date: Date) -> String {
        lock.lock()
        defer { lock.unlock() }
        return mediumDateTimeFormatter.string(from: date)
    }

    public static func backupTimestamp(_ date: Date = Date()) -> String {
        lock.lock()
        defer { lock.unlock() }
        return backupTimestampFormatter.string(from: date)
    }

    public static func fileBytes(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 KB" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}
