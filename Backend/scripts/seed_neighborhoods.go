package main

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"log"
	"os"

	_ "github.com/lib/pq"
)

// GeoJSON structures
type FeatureCollection struct {
	Type     string    `json:"type"`
	Features []Feature `json:"features"`
}

type Feature struct {
	Type       string          `json:"type"`
	ID         string          `json:"id"`
	Properties json.RawMessage `json:"properties"`
	Geometry   Geometry        `json:"geometry"`
}

type Geometry struct {
	Type        string          `json:"type"`
	Coordinates json.RawMessage `json:"coordinates"`
}

func main() {
	if len(os.Args) < 2 {
		log.Fatal("Usage: go run seed_neighborhoods.go <geojson_file>")
	}

	geojsonFile := os.Args[1]

	// Read GeoJSON
	data, err := os.ReadFile(geojsonFile)
	if err != nil {
		log.Fatalf("Failed to read GeoJSON file: %v", err)
	}

	var fc FeatureCollection
	if err := json.Unmarshal(data, &fc); err != nil {
		log.Fatalf("Failed to parse GeoJSON: %v", err)
	}

	// Connect to database
	dsn := fmt.Sprintf("host=%s port=%s user=%s password=%s dbname=%s sslmode=disable",
		getEnv("DB_HOST", "localhost"),
		getEnv("DB_PORT", "5432"),
		getEnv("DB_USER", "roam"),
		getEnv("DB_PASSWORD", "roam"),
		getEnv("DB_NAME", "roam"),
	)

	db, err := sql.Open("postgres", dsn)
	if err != nil {
		log.Fatalf("Failed to connect to database: %v", err)
	}
	defer db.Close()

	if err := db.Ping(); err != nil {
		log.Fatalf("Failed to ping database: %v", err)
	}

	log.Printf("Found %d features in GeoJSON", len(fc.Features))

	// Merge sub-neighborhoods into parent neighborhoods by nhood field.
	// The dataset has features like "Seattle:Ballard:Loyal Heights" — we use
	// the nhood-level grouping and filter to city=Seattle only.
	type nhoodEntry struct {
		name     string
		geomJSON []string // collect geometries to merge via ST_Union
	}

	neighborhoods := make(map[string]*nhoodEntry)

	for _, feature := range fc.Features {
		if feature.Geometry.Type != "Polygon" && feature.Geometry.Type != "MultiPolygon" {
			continue
		}

		var props map[string]any
		if err := json.Unmarshal(feature.Properties, &props); err != nil {
			continue
		}

		// Filter to Seattle only
		city, _ := props["city"].(string)
		if city != "Seattle" {
			continue
		}

		// Use nhood (parent neighborhood) as the grouping key
		nhood, _ := props["nhood"].(string)
		if nhood == "" {
			nhood, _ = props["name"].(string)
		}
		if nhood == "" {
			continue
		}

		geomBytes, err := json.Marshal(feature.Geometry)
		if err != nil {
			continue
		}

		if entry, ok := neighborhoods[nhood]; ok {
			entry.geomJSON = append(entry.geomJSON, string(geomBytes))
		} else {
			neighborhoods[nhood] = &nhoodEntry{
				name:     nhood,
				geomJSON: []string{string(geomBytes)},
			}
		}
	}

	log.Printf("Found %d Seattle neighborhoods to insert", len(neighborhoods))

	inserted := 0
	for _, entry := range neighborhoods {
		if len(entry.geomJSON) == 1 {
			// Single polygon
			_, err = db.Exec(`
				INSERT INTO neighborhoods (name, boundary)
				VALUES ($1, ST_SetSRID(ST_GeomFromGeoJSON($2), 4326))
				ON CONFLICT (name) DO UPDATE SET boundary = ST_SetSRID(ST_GeomFromGeoJSON($2), 4326)
			`, entry.name, entry.geomJSON[0])
		} else {
			// Multiple sub-neighborhoods — union them into one boundary
			// Build a SQL expression that unions all geometries
			query := "INSERT INTO neighborhoods (name, boundary) VALUES ($1, ST_Union(ARRAY["
			params := []any{entry.name}
			for i, g := range entry.geomJSON {
				if i > 0 {
					query += ","
				}
				query += fmt.Sprintf("ST_SetSRID(ST_GeomFromGeoJSON($%d), 4326)", i+2)
				params = append(params, g)
			}
			query += "])) ON CONFLICT (name) DO UPDATE SET boundary = EXCLUDED.boundary"
			_, err = db.Exec(query, params...)
		}

		if err != nil {
			log.Printf("Failed to insert %s: %v", entry.name, err)
			continue
		}

		inserted++
		log.Printf("Inserted: %s (%d sub-areas merged)", entry.name, len(entry.geomJSON))
	}

	log.Printf("Done. Inserted %d Seattle neighborhoods.", inserted)
}

func getEnv(key, fallback string) string {
	if val := os.Getenv(key); val != "" {
		return val
	}
	return fallback
}
