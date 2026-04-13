package handlers

import "net/http"

type NeighborhoodResponse struct {
	ID       string      `json:"id"`
	Name     string      `json:"name"`
	Boundary [][]float64 `json:"boundary"` // [lng, lat] pairs
}

// GET /api/v1/neighborhoods
func ListNeighborhoods(w http.ResponseWriter, r *http.Request) {
	// TODO: Return all Seattle neighborhoods with boundaries
	respondJSON(w, http.StatusOK, map[string]any{
		"neighborhoods": []NeighborhoodResponse{},
		"total":         0,
	})
}
