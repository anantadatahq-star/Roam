package handlers

import (
	"encoding/json"
	"net/http"

	"github.com/roamapp/backend/internal/middleware"
	"github.com/roamapp/backend/internal/services"
)

type FogHandler struct {
	fog *services.FogService
}

func NewFogHandler(fog *services.FogService) *FogHandler {
	return &FogHandler{fog: fog}
}

type ClearFogRequest struct {
	Points []services.GPSPoint `json:"points"`
}

// POST /api/v1/fog/clear
func (h *FogHandler) ClearFog(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r)

	var req ClearFogRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	if len(req.Points) == 0 {
		respondError(w, http.StatusBadRequest, "no_points", "At least one GPS point is required")
		return
	}

	result, err := h.fog.ClearFogFromPoints(r.Context(), userID, req.Points)
	if err != nil {
		respondError(w, http.StatusInternalServerError, "clear_failed", "Failed to clear fog")
		return
	}

	respondJSON(w, http.StatusOK, result)
}

// GET /api/v1/fog/coverage
func (h *FogHandler) GetCoverage(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r)

	result, err := h.fog.GetCoverage(r.Context(), userID)
	if err != nil {
		respondError(w, http.StatusInternalServerError, "coverage_failed", "Failed to get coverage")
		return
	}

	respondJSON(w, http.StatusOK, result)
}

// GET /api/v1/fog/tiles
func (h *FogHandler) GetFogTiles(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r)

	tiles, err := h.fog.GetUserTiles(r.Context(), userID)
	if err != nil {
		respondError(w, http.StatusInternalServerError, "tiles_failed", "Failed to get fog tiles")
		return
	}

	respondJSON(w, http.StatusOK, map[string]any{
		"tiles": tiles,
		"total": len(tiles),
	})
}
