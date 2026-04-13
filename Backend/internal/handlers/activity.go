package handlers

import (
	"encoding/json"
	"net/http"

	"github.com/roamapp/backend/internal/services"
)

type CreateActivityRequest struct {
	ActivityType string               `json:"activity_type"` // walk, run
	StartTime    string               `json:"start_time"`
	EndTime      string               `json:"end_time,omitempty"`
	Points       []services.GPSPoint  `json:"points"`
}

type ActivityResponse struct {
	ID             string  `json:"id"`
	ActivityType   string  `json:"activity_type"`
	StartTime      string  `json:"start_time"`
	EndTime        string  `json:"end_time"`
	DistanceMeters float64 `json:"distance_meters"`
	TilesCleared   int     `json:"tiles_cleared"`
	DurationSec    int     `json:"duration_sec"`
}

// POST /api/v1/activities
func CreateActivity(w http.ResponseWriter, r *http.Request) {
	var req CreateActivityRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	// TODO: Store activity, process GPS points for fog clearing
	resp := ActivityResponse{
		ID:           "",
		ActivityType: req.ActivityType,
		StartTime:    req.StartTime,
	}
	respondJSON(w, http.StatusCreated, resp)
}

// GET /api/v1/activities
func ListActivities(w http.ResponseWriter, r *http.Request) {
	// TODO: Query activities for authenticated user
	respondJSON(w, http.StatusOK, map[string]any{
		"activities": []ActivityResponse{},
		"total":      0,
	})
}

// GET /api/v1/activities/{id}
func GetActivity(w http.ResponseWriter, r *http.Request) {
	// TODO: Get single activity with route
	respondError(w, http.StatusNotFound, "not_found", "Activity not found")
}
