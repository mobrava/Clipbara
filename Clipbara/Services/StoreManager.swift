import Foundation
import os.log
import SQLite3

enum StoreManager {

    static let logger = Logger(
        subsystem: "com.minsang.PasteClip",
        category: "StoreManager"
    )

    private static let storeDirectoryName = "com.minsang.PasteClip"
    private static let storeFileName = "PasteClip.store"
    private static let legacyStoreFileName = "default.store"
    // SwiftData external storage: .{storeName_without_ext}_SUPPORT/_EXTERNAL_DATA/
    private static let legacySupportDirName = ".default_SUPPORT"
    private static let newSupportDirName = ".PasteClip_SUPPORT"

    /// 정식 store URL을 반환. 기존 default.store가 있으면 자동 마이그레이션.
    static func resolveStoreURL() -> URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent(storeDirectoryName, isDirectory: true)
        try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)

        let newStoreURL = appDir.appendingPathComponent(storeFileName)

        if fm.fileExists(atPath: newStoreURL.path) {
            logger.info("Using existing store at \(newStoreURL.path)")
            return newStoreURL
        }

        // 기존 default.store에서 마이그레이션
        let legacyURL = appSupport.appendingPathComponent(legacyStoreFileName)
        if fm.fileExists(atPath: legacyURL.path) {
            logger.info("Found legacy store, migrating...")
            migrateStore(from: legacyURL, to: newStoreURL, fm: fm)
        } else {
            logger.info("No existing store found, creating fresh")
        }

        return newStoreURL
    }

    /// store + WAL + SHM + external storage 모두 백업
    static func backupStore(at storeURL: URL) {
        let fm = FileManager.default
        let dir = storeURL.deletingLastPathComponent()
        let name = storeURL.lastPathComponent

        for suffix in ["", "-wal", "-shm"] {
            let src = dir.appendingPathComponent(name + suffix)
            let dst = dir.appendingPathComponent(name + ".backup" + suffix)
            guard fm.fileExists(atPath: src.path) else { continue }
            try? fm.removeItem(at: dst)
            try? fm.copyItem(at: src, to: dst)
        }

        let srcSupport = dir.appendingPathComponent(newSupportDirName)
        let dstSupport = dir.appendingPathComponent(newSupportDirName + ".backup")
        if fm.fileExists(atPath: srcSupport.path) {
            try? fm.removeItem(at: dstSupport)
            try? fm.copyItem(at: srcSupport, to: dstSupport)
        }

        logger.info("Backup created")
    }

    /// Indexes for sorting history by copy date and for the duplicate check
    /// by content hash, which otherwise read the whole table on every copy.
    /// SwiftData's `#Index` needs macOS 15, so they are added with SQLite
    /// before the container opens. Core Data leaves indexes it didn't create
    /// alone and drops them with the table if a migration rebuilds it, so the
    /// store stays readable by builds without this, and the next launch puts
    /// them back. A store that doesn't exist yet gets them on the next launch.
    static func addIndexes(at storeURL: URL) {
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return }
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(storeURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { return }
        sqlite3_busy_timeout(db, 1000)
        let sql = """
            CREATE INDEX IF NOT EXISTS CLIPBARA_ZCLIPBOARDITEM_ZCOPIEDAT ON ZCLIPBOARDITEM (ZCOPIEDAT);
            CREATE INDEX IF NOT EXISTS CLIPBARA_ZCLIPBOARDITEM_ZCONTENTHASH ON ZCLIPBOARDITEM (ZCONTENTHASH);
            """
        if sqlite3_exec(db, sql, nil, nil, nil) != SQLITE_OK {
            logger.error("Could not add indexes: \(String(cString: sqlite3_errmsg(db)))")
        }
    }

    /// 손상 복구용: store 및 관련 파일을 지우지 않고 옆으로 옮긴다.
    /// 삭제하면 다음 실행의 backupStore()가 빈 store로 백업을 덮어써서 기록이 영구히 사라진다.
    /// 설정 오류처럼 파일이 멀쩡한데 열기만 실패한 경우에도 복구할 수 있게 남겨 둔다.
    static func quarantineStore(at storeURL: URL) {
        let fm = FileManager.default
        let dir = storeURL.deletingLastPathComponent()
        let name = storeURL.lastPathComponent
        let stamp = Int(Date().timeIntervalSince1970)
        let quarantine = dir.appendingPathComponent("Quarantine-\(stamp)", isDirectory: true)
        try? fm.createDirectory(at: quarantine, withIntermediateDirectories: true)

        for suffix in ["", "-wal", "-shm", ".backup", ".backup-wal", ".backup-shm"] {
            let src = dir.appendingPathComponent(name + suffix)
            guard fm.fileExists(atPath: src.path) else { continue }
            if suffix.hasPrefix(".backup") {
                try? fm.copyItem(at: src, to: quarantine.appendingPathComponent(name + suffix))
            } else {
                try? fm.moveItem(at: src, to: quarantine.appendingPathComponent(name + suffix))
            }
        }
        let support = dir.appendingPathComponent(newSupportDirName)
        if fm.fileExists(atPath: support.path) {
            try? fm.moveItem(at: support, to: quarantine.appendingPathComponent(newSupportDirName))
        }
        logger.error("Moved unreadable store to \(quarantine.path)")
    }

    // MARK: - Private

    private static func migrateStore(from source: URL, to destination: URL, fm: FileManager) {
        let sourceDir = source.deletingLastPathComponent()
        let destDir = destination.deletingLastPathComponent()
        let sourceName = source.lastPathComponent
        let destName = destination.lastPathComponent

        // .store, -wal, -shm 이동
        for suffix in ["", "-wal", "-shm"] {
            let src = sourceDir.appendingPathComponent(sourceName + suffix)
            let dst = destDir.appendingPathComponent(destName + suffix)
            guard fm.fileExists(atPath: src.path) else { continue }
            do {
                try fm.moveItem(at: src, to: dst)
                logger.info("Moved \(src.lastPathComponent)")
            } catch {
                logger.error("Failed to move \(src.lastPathComponent): \(error.localizedDescription)")
                if suffix.isEmpty { return } // 메인 store 실패 시 중단
            }
        }

        // External storage 디렉토리 이동
        let srcSupport = sourceDir.appendingPathComponent(legacySupportDirName)
        let dstSupport = destDir.appendingPathComponent(newSupportDirName)
        if fm.fileExists(atPath: srcSupport.path) {
            do {
                try fm.moveItem(at: srcSupport, to: dstSupport)
                logger.info("Moved external storage directory")
            } catch {
                logger.error("Failed to move external storage: \(error.localizedDescription)")
            }
        }

        // 레거시 백업 정리
        for suffix in [".backup", ".backup-wal", ".backup-shm"] {
            try? fm.removeItem(at: sourceDir.appendingPathComponent(sourceName + suffix))
        }

        logger.info("Migration complete")
    }
}
