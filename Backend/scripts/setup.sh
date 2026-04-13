#!/bin/bash
set -e

echo "=== Roam Backend Setup ==="

# Wait for postgres to be ready (using docker exec instead of local psql)
echo "Waiting for PostgreSQL..."
until docker exec roam-postgres-1 pg_isready -U roam 2>/dev/null; do
    sleep 1
done
echo "PostgreSQL is ready!"

# Run migrations via docker exec
echo "Running migrations..."
docker exec -i roam-postgres-1 psql -U roam -d roam < migrations/001_initial_schema.up.sql
echo "Migrations complete!"

# Seed neighborhoods
echo "Seeding Seattle neighborhoods..."
cd scripts && go run seed_neighborhoods.go ../data/seattle_neighborhoods.geojson
echo "Seed complete!"

echo ""
echo "=== Setup Complete ==="
echo "Start the API server: go run ./cmd/server"
