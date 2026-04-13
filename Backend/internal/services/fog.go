package services

import (
	"context"
	"fmt"
	"math"

	"github.com/roamapp/backend/internal/database"
)

const (
	// Grid cell size in meters
	TileSize = 30.0

	// Earth's radius in meters
	EarthRadius = 6371000.0

	// Seattle approximate center for reference
	SeattleLat = 47.6062
	SeattleLng = -122.3321
)

type FogService struct {
	db *database.DB
}

type TileCoord struct {
	X int `json:"x"`
	Y int `json:"y"`
}

type GPSPoint struct {
	Latitude  float64 `json:"latitude"`
	Longitude float64 `json:"longitude"`
}

type ClearResult struct {
	NewTilesCleared int         `json:"new_tiles_cleared"`
	TotalCleared    int         `json:"total_cleared"`
	ClearedTiles    []TileCoord `json:"cleared_tiles"`
}

type CoverageResult struct {
	CityPercent     float64              `json:"city_percent"`
	TotalCleared    int                  `json:"total_cleared"`
	RoamRangeMeters float64              `json:"roam_range_meters"`
	Neighborhoods   []NeighborhoodStats  `json:"neighborhoods"`
}

type NeighborhoodStats struct {
	ID           string  `json:"id"`
	Name         string  `json:"name"`
	Percent      float64 `json:"percent"`
	TotalTiles   int     `json:"total_tiles"`
	ClearedTiles int     `json:"cleared_tiles"`
}

func NewFogService(db *database.DB) *FogService {
	return &FogService{db: db}
}

// LatLngToTile converts a GPS coordinate to a tile grid coordinate.
// Uses equirectangular projection with a 30m grid cell size.
// The grid origin is at (0°, 0°) and extends in all directions.
func LatLngToTile(lat, lng float64) TileCoord {
	// Convert latitude offset to meters (1° lat ≈ 111,320 m)
	yMeters := lat * (math.Pi / 180.0) * EarthRadius

	// Convert longitude offset to meters (depends on latitude)
	xMeters := lng * (math.Pi / 180.0) * EarthRadius * math.Cos(lat*math.Pi/180.0)

	return TileCoord{
		X: int(math.Floor(xMeters / TileSize)),
		Y: int(math.Floor(yMeters / TileSize)),
	}
}

// TileToLatLng converts a tile coordinate back to the center lat/lng of that tile
func TileToLatLng(t TileCoord) (float64, float64) {
	yMeters := (float64(t.Y) + 0.5) * TileSize
	lat := yMeters / (EarthRadius * math.Pi / 180.0)

	xMeters := (float64(t.X) + 0.5) * TileSize
	lng := xMeters / (EarthRadius * math.Pi / 180.0 * math.Cos(lat*math.Pi/180.0))

	return lat, lng
}

// GetTilesInRadius returns all tile coordinates within a given radius (meters)
// of a GPS point. For a 30m radius, this typically returns 1-9 tiles.
func GetTilesInRadius(lat, lng, radiusMeters float64) []TileCoord {
	center := LatLngToTile(lat, lng)

	// How many tiles to check in each direction
	gridRadius := int(math.Ceil(radiusMeters / TileSize))

	var tiles []TileCoord
	for dx := -gridRadius; dx <= gridRadius; dx++ {
		for dy := -gridRadius; dy <= gridRadius; dy++ {
			candidate := TileCoord{X: center.X + dx, Y: center.Y + dy}

			// Check if tile center is within radius
			tileLat, tileLng := TileToLatLng(candidate)
			dist := haversineDistance(lat, lng, tileLat, tileLng)
			if dist <= radiusMeters {
				tiles = append(tiles, candidate)
			}
		}
	}

	return tiles
}

// ClearFogFromPoints processes GPS points, marks tiles as cleared, returns results
func (s *FogService) ClearFogFromPoints(ctx context.Context, userID string, points []GPSPoint) (*ClearResult, error) {
	// Collect all unique tiles that should be cleared
	tileSet := make(map[TileCoord]bool)
	for _, p := range points {
		tiles := GetTilesInRadius(p.Latitude, p.Longitude, TileSize)
		for _, t := range tiles {
			tileSet[t] = true
		}
	}

	// Batch insert tiles (INSERT OR IGNORE for already-cleared tiles)
	newCount := 0
	var clearedTiles []TileCoord

	for tile := range tileSet {
		result, err := s.db.ExecContext(ctx, `
			INSERT INTO fog_tiles (user_id, tile_x, tile_y)
			VALUES ($1, $2, $3)
			ON CONFLICT (user_id, tile_x, tile_y) DO NOTHING
		`, userID, tile.X, tile.Y)
		if err != nil {
			return nil, fmt.Errorf("insert tile (%d,%d): %w", tile.X, tile.Y, err)
		}

		rows, _ := result.RowsAffected()
		if rows > 0 {
			newCount++
			clearedTiles = append(clearedTiles, tile)
		}
	}

	// Update roam range
	if err := s.updateRoamRange(ctx, userID, points); err != nil {
		// Non-fatal — log but don't fail the request
		fmt.Printf("warning: failed to update roam range: %v\n", err)
	}

	// Get total cleared count
	var total int
	err := s.db.QueryRowContext(ctx,
		"SELECT COUNT(*) FROM fog_tiles WHERE user_id = $1", userID,
	).Scan(&total)
	if err != nil {
		return nil, fmt.Errorf("count tiles: %w", err)
	}

	return &ClearResult{
		NewTilesCleared: newCount,
		TotalCleared:    total,
		ClearedTiles:    clearedTiles,
	}, nil
}

// GetCoverage calculates fog coverage stats for a user
func (s *FogService) GetCoverage(ctx context.Context, userID string) (*CoverageResult, error) {
	// Get total cleared tiles
	var totalCleared int
	err := s.db.QueryRowContext(ctx,
		"SELECT COUNT(*) FROM fog_tiles WHERE user_id = $1", userID,
	).Scan(&totalCleared)
	if err != nil {
		return nil, fmt.Errorf("count tiles: %w", err)
	}

	// Get roam range
	var roamRange float64
	err = s.db.QueryRowContext(ctx,
		"SELECT roam_range_meters FROM users WHERE id = $1", userID,
	).Scan(&roamRange)
	if err != nil {
		return nil, fmt.Errorf("get roam range: %w", err)
	}

	// Get per-neighborhood coverage
	rows, err := s.db.QueryContext(ctx, `
		SELECT n.id, n.name, n.total_tiles,
		       COUNT(ft.tile_x) as cleared
		FROM neighborhoods n
		LEFT JOIN fog_tiles ft ON ft.user_id = $1
		    AND ST_Contains(n.boundary, ST_SetSRID(ST_MakePoint(
		        -- Convert tile back to lng/lat for containment check
		        (ft.tile_x * $2 + $2/2) / ($3 * COS(RADIANS($4))),
		        (ft.tile_y * $2 + $2/2) / $3
		    ), 4326))
		GROUP BY n.id, n.name, n.total_tiles
		ORDER BY n.name
	`, userID, TileSize, EarthRadius*math.Pi/180.0, SeattleLat)
	if err != nil {
		// If the spatial query fails, fall back to simple counts
		return &CoverageResult{
			TotalCleared:    totalCleared,
			RoamRangeMeters: roamRange,
			Neighborhoods:   []NeighborhoodStats{},
		}, nil
	}
	defer rows.Close()

	var neighborhoods []NeighborhoodStats
	var totalNeighborhoodTiles int

	for rows.Next() {
		var ns NeighborhoodStats
		if err := rows.Scan(&ns.ID, &ns.Name, &ns.TotalTiles, &ns.ClearedTiles); err != nil {
			continue
		}
		if ns.TotalTiles > 0 {
			ns.Percent = float64(ns.ClearedTiles) / float64(ns.TotalTiles) * 100.0
		}
		totalNeighborhoodTiles += ns.TotalTiles
		neighborhoods = append(neighborhoods, ns)
	}

	// City-wide coverage
	cityPercent := 0.0
	if totalNeighborhoodTiles > 0 {
		cityPercent = float64(totalCleared) / float64(totalNeighborhoodTiles) * 100.0
	}

	return &CoverageResult{
		CityPercent:     cityPercent,
		TotalCleared:    totalCleared,
		RoamRangeMeters: roamRange,
		Neighborhoods:   neighborhoods,
	}, nil
}

// GetUserTiles returns all cleared tile coordinates for a user
func (s *FogService) GetUserTiles(ctx context.Context, userID string) ([]TileCoord, error) {
	rows, err := s.db.QueryContext(ctx,
		"SELECT tile_x, tile_y FROM fog_tiles WHERE user_id = $1", userID,
	)
	if err != nil {
		return nil, fmt.Errorf("query tiles: %w", err)
	}
	defer rows.Close()

	var tiles []TileCoord
	for rows.Next() {
		var t TileCoord
		if err := rows.Scan(&t.X, &t.Y); err != nil {
			continue
		}
		tiles = append(tiles, t)
	}
	return tiles, nil
}

// updateRoamRange updates the user's roam range if any point is farther from home
func (s *FogService) updateRoamRange(ctx context.Context, userID string, points []GPSPoint) error {
	// Get user's home location
	var homeLat, homeLng *float64
	err := s.db.QueryRowContext(ctx,
		"SELECT home_latitude, home_longitude FROM users WHERE id = $1", userID,
	).Scan(&homeLat, &homeLng)
	if err != nil || homeLat == nil || homeLng == nil {
		return nil // No home set — skip
	}

	// Find farthest point
	var maxDist float64
	for _, p := range points {
		dist := haversineDistance(*homeLat, *homeLng, p.Latitude, p.Longitude)
		if dist > maxDist {
			maxDist = dist
		}
	}

	// Update only if new range is larger (one-way ratchet)
	_, err = s.db.ExecContext(ctx, `
		UPDATE users SET roam_range_meters = GREATEST(roam_range_meters, $1)
		WHERE id = $2
	`, maxDist, userID)
	return err
}

// haversineDistance calculates distance in meters between two lat/lng points
func haversineDistance(lat1, lng1, lat2, lng2 float64) float64 {
	dLat := (lat2 - lat1) * math.Pi / 180.0
	dLng := (lng2 - lng1) * math.Pi / 180.0

	a := math.Sin(dLat/2)*math.Sin(dLat/2) +
		math.Cos(lat1*math.Pi/180.0)*math.Cos(lat2*math.Pi/180.0)*
			math.Sin(dLng/2)*math.Sin(dLng/2)

	c := 2 * math.Atan2(math.Sqrt(a), math.Sqrt(1-a))
	return EarthRadius * c
}
