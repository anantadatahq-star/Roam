import Foundation
import SQLite3

final class LocalStore {
    static let shared = LocalStore()

    private var db: OpaquePointer?

    private init() {
        openDatabase()
        createTables()
    }

    deinit {
        sqlite3_close(db)
    }

    private func openDatabase() {
        let fileURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("roam.sqlite")

        if sqlite3_open(fileURL.path, &db) != SQLITE_OK {
            print("[LocalStore] Failed to open database")
        }
    }

    private func createTables() {
        let tables = """
        CREATE TABLE IF NOT EXISTS fog_tiles (
            x INTEGER NOT NULL,
            y INTEGER NOT NULL,
            cleared_at TEXT NOT NULL,
            visit_count INTEGER NOT NULL DEFAULT 1,
            last_visited_at TEXT NOT NULL,
            synced INTEGER DEFAULT 0,
            PRIMARY KEY (x, y)
        );

        CREATE TABLE IF NOT EXISTS gps_buffer (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            timestamp TEXT NOT NULL,
            synced INTEGER DEFAULT 0
        );

        CREATE TABLE IF NOT EXISTS activities (
            id TEXT PRIMARY KEY,
            start_time TEXT NOT NULL,
            end_time TEXT,
            activity_type TEXT NOT NULL,
            distance_meters REAL DEFAULT 0,
            tiles_cleared INTEGER DEFAULT 0,
            is_active INTEGER DEFAULT 1
        );

        CREATE TABLE IF NOT EXISTS activity_points (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            activity_id TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            timestamp TEXT NOT NULL,
            FOREIGN KEY (activity_id) REFERENCES activities(id) ON DELETE CASCADE
        );
        CREATE INDEX IF NOT EXISTS idx_activity_points_activity ON activity_points(activity_id);

        CREATE TABLE IF NOT EXISTS settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
        );
        """

        var errmsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, tables, nil, nil, &errmsg) != SQLITE_OK {
            if let errmsg {
                print("[LocalStore] Table creation error: \(String(cString: errmsg))")
                sqlite3_free(errmsg)
            }
        }
    }

    // MARK: - Fog Tiles

    func markTileCleared(x: Int, y: Int) {
        // Insert new tile or increment visit count on re-visit
        let now = ISO8601DateFormatter().string(from: Date())
        let sql = """
            INSERT INTO fog_tiles (x, y, cleared_at, visit_count, last_visited_at, synced)
            VALUES (?, ?, ?, 1, ?, 0)
            ON CONFLICT(x, y) DO UPDATE SET
                visit_count = visit_count + 1,
                last_visited_at = excluded.last_visited_at,
                synced = 0
        """
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(x))
            sqlite3_bind_int(stmt, 2, Int32(y))
            sqlite3_bind_text(stmt, 3, now, -1, nil)
            sqlite3_bind_text(stmt, 4, now, -1, nil)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func getVisitCount(x: Int, y: Int) -> Int {
        let sql = "SELECT visit_count FROM fog_tiles WHERE x = ? AND y = ?"
        var stmt: OpaquePointer?
        var count = 0
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(x))
            sqlite3_bind_int(stmt, 2, Int32(y))
            if sqlite3_step(stmt) == SQLITE_ROW {
                count = Int(sqlite3_column_int(stmt, 0))
            }
        }
        sqlite3_finalize(stmt)
        return count
    }

    func loadTilesWithVisits() -> [(tile: TileCoord, visits: Int)] {
        let sql = "SELECT x, y, visit_count FROM fog_tiles"
        var stmt: OpaquePointer?
        var tiles: [(tile: TileCoord, visits: Int)] = []
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                let x = Int(sqlite3_column_int(stmt, 0))
                let y = Int(sqlite3_column_int(stmt, 1))
                let v = Int(sqlite3_column_int(stmt, 2))
                tiles.append((TileCoord(x: x, y: y), v))
            }
        }
        sqlite3_finalize(stmt)
        return tiles
    }

    func isTileCleared(x: Int, y: Int) -> Bool {
        let sql = "SELECT 1 FROM fog_tiles WHERE x = ? AND y = ?"
        var stmt: OpaquePointer?
        var cleared = false
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(x))
            sqlite3_bind_int(stmt, 2, Int32(y))
            cleared = sqlite3_step(stmt) == SQLITE_ROW
        }
        sqlite3_finalize(stmt)
        return cleared
    }

    func getClearedTileCount() -> Int {
        let sql = "SELECT COUNT(*) FROM fog_tiles"
        var stmt: OpaquePointer?
        var count = 0
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            if sqlite3_step(stmt) == SQLITE_ROW {
                count = Int(sqlite3_column_int(stmt, 0))
            }
        }
        sqlite3_finalize(stmt)
        return count
    }

    func getUnsyncedTiles() -> [(x: Int, y: Int, clearedAt: String)] {
        let sql = "SELECT x, y, cleared_at FROM fog_tiles WHERE synced = 0"
        var stmt: OpaquePointer?
        var tiles: [(x: Int, y: Int, clearedAt: String)] = []
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                let x = Int(sqlite3_column_int(stmt, 0))
                let y = Int(sqlite3_column_int(stmt, 1))
                let clearedAt = String(cString: sqlite3_column_text(stmt, 2))
                tiles.append((x: x, y: y, clearedAt: clearedAt))
            }
        }
        sqlite3_finalize(stmt)
        return tiles
    }

    func loadClearedTiles() -> [TileCoord] {
        let sql = "SELECT x, y FROM fog_tiles"
        var stmt: OpaquePointer?
        var tiles: [TileCoord] = []
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                let x = Int(sqlite3_column_int(stmt, 0))
                let y = Int(sqlite3_column_int(stmt, 1))
                tiles.append(TileCoord(x: x, y: y))
            }
        }
        sqlite3_finalize(stmt)
        return tiles
    }

    func resetAllFog() {
        sqlite3_exec(db, "DELETE FROM fog_tiles", nil, nil, nil)
    }

    func markTilesSynced(tiles: [(x: Int, y: Int)]) {
        for tile in tiles {
            let sql = "UPDATE fog_tiles SET synced = 1 WHERE x = ? AND y = ?"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int(stmt, 1, Int32(tile.x))
                sqlite3_bind_int(stmt, 2, Int32(tile.y))
                sqlite3_step(stmt)
            }
            sqlite3_finalize(stmt)
        }
    }

    // MARK: - Activities

    func saveActivity(id: String, startTime: Date, endTime: Date?, type: String, distance: Double, tilesCleared: Int, isActive: Bool) {
        let sql = """
            INSERT OR REPLACE INTO activities (id, start_time, end_time, activity_type, distance_meters, tiles_cleared, is_active)
            VALUES (?, ?, ?, ?, ?, ?, ?)
        """
        let fmt = ISO8601DateFormatter()
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, id, -1, nil)
            sqlite3_bind_text(stmt, 2, fmt.string(from: startTime), -1, nil)
            if let end = endTime {
                sqlite3_bind_text(stmt, 3, fmt.string(from: end), -1, nil)
            } else {
                sqlite3_bind_null(stmt, 3)
            }
            sqlite3_bind_text(stmt, 4, type, -1, nil)
            sqlite3_bind_double(stmt, 5, distance)
            sqlite3_bind_int(stmt, 6, Int32(tilesCleared))
            sqlite3_bind_int(stmt, 7, isActive ? 1 : 0)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func addActivityPoint(activityID: String, latitude: Double, longitude: Double, timestamp: Date) {
        let sql = "INSERT INTO activity_points (activity_id, latitude, longitude, timestamp) VALUES (?, ?, ?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, activityID, -1, nil)
            sqlite3_bind_double(stmt, 2, latitude)
            sqlite3_bind_double(stmt, 3, longitude)
            sqlite3_bind_text(stmt, 4, ISO8601DateFormatter().string(from: timestamp), -1, nil)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func loadActivityPoints(activityID: String) -> [(latitude: Double, longitude: Double, timestamp: Date)] {
        let sql = "SELECT latitude, longitude, timestamp FROM activity_points WHERE activity_id = ? ORDER BY id ASC"
        var stmt: OpaquePointer?
        var rows: [(latitude: Double, longitude: Double, timestamp: Date)] = []
        let fmt = ISO8601DateFormatter()
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, activityID, -1, nil)
            while sqlite3_step(stmt) == SQLITE_ROW {
                let lat = sqlite3_column_double(stmt, 0)
                let lng = sqlite3_column_double(stmt, 1)
                guard let tsP = sqlite3_column_text(stmt, 2) else { continue }
                let tsStr = String(cString: tsP)
                if let ts = fmt.date(from: tsStr) {
                    rows.append((lat, lng, ts))
                }
            }
        }
        sqlite3_finalize(stmt)
        return rows
    }

    func loadActivities(limit: Int = 50) -> [(id: String, startTime: Date, endTime: Date?, type: String, distance: Double, tilesCleared: Int)] {
        let sql = "SELECT id, start_time, end_time, activity_type, distance_meters, tiles_cleared FROM activities ORDER BY start_time DESC LIMIT ?"
        var stmt: OpaquePointer?
        var rows: [(id: String, startTime: Date, endTime: Date?, type: String, distance: Double, tilesCleared: Int)] = []
        let fmt = ISO8601DateFormatter()
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_int(stmt, 1, Int32(limit))
            while sqlite3_step(stmt) == SQLITE_ROW {
                guard let idP = sqlite3_column_text(stmt, 0),
                      let startP = sqlite3_column_text(stmt, 1),
                      let typeP = sqlite3_column_text(stmt, 3) else { continue }

                let id = String(cString: idP)
                let startStr = String(cString: startP)
                let type = String(cString: typeP)
                let endStr: String? = {
                    if let p = sqlite3_column_text(stmt, 2) { return String(cString: p) }
                    return nil
                }()
                let distance = sqlite3_column_double(stmt, 4)
                let tiles = Int(sqlite3_column_int(stmt, 5))

                guard let start = fmt.date(from: startStr) else { continue }
                let end = endStr.flatMap { fmt.date(from: $0) }
                rows.append((id, start, end, type, distance, tiles))
            }
        }
        sqlite3_finalize(stmt)
        return rows
    }

    // MARK: - Settings

    func setSetting(key: String, value: String) {
        let sql = "INSERT OR REPLACE INTO settings (key, value) VALUES (?, ?)"
        var stmt: OpaquePointer?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, key, -1, nil)
            sqlite3_bind_text(stmt, 2, value, -1, nil)
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
    }

    func getSetting(key: String) -> String? {
        let sql = "SELECT value FROM settings WHERE key = ?"
        var stmt: OpaquePointer?
        var value: String?
        if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
            sqlite3_bind_text(stmt, 1, key, -1, nil)
            if sqlite3_step(stmt) == SQLITE_ROW {
                value = String(cString: sqlite3_column_text(stmt, 0))
            }
        }
        sqlite3_finalize(stmt)
        return value
    }
}
