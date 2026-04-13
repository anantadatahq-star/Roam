package handlers

import (
	"encoding/json"
	"net/http"
)

type CreateGroupRequest struct {
	Name        string `json:"name"`
	Description string `json:"description,omitempty"`
}

type GroupResponse struct {
	ID          string           `json:"id"`
	Name        string           `json:"name"`
	Description string           `json:"description"`
	OwnerID     string           `json:"owner_id"`
	Members     []MemberResponse `json:"members"`
	ActiveZone  *ZoneResponse    `json:"active_zone,omitempty"`
	CreatedAt   string           `json:"created_at"`
}

type MemberResponse struct {
	UserID      string  `json:"user_id"`
	Username    string  `json:"username"`
	DisplayName string  `json:"display_name"`
	Coverage    float64 `json:"coverage_percent"`
	Role        string  `json:"role"`
}

type ZoneResponse struct {
	NeighborhoodID   string  `json:"neighborhood_id"`
	NeighborhoodName string  `json:"neighborhood_name"`
	Progress         float64 `json:"progress_percent"`
}

type InviteRequest struct {
	Username string `json:"username"`
}

// POST /api/v1/groups
func CreateGroup(w http.ResponseWriter, r *http.Request) {
	var req CreateGroupRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	// TODO: Check free tier limit (1 group), create group
	respondJSON(w, http.StatusCreated, GroupResponse{
		Name: req.Name,
	})
}

// GET /api/v1/groups
func ListGroups(w http.ResponseWriter, r *http.Request) {
	respondJSON(w, http.StatusOK, map[string]any{
		"groups": []GroupResponse{},
	})
}

// GET /api/v1/groups/{id}
func GetGroup(w http.ResponseWriter, r *http.Request) {
	respondError(w, http.StatusNotFound, "not_found", "Group not found")
}

// POST /api/v1/groups/{id}/invite
func InviteToGroup(w http.ResponseWriter, r *http.Request) {
	var req InviteRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	// TODO: Search user by username, send invite
	respondJSON(w, http.StatusOK, map[string]string{
		"status": "invited",
	})
}

// GET /api/v1/groups/{id}/fog
func GetGroupFog(w http.ResponseWriter, r *http.Request) {
	// TODO: Aggregate fog tiles from all group members
	respondJSON(w, http.StatusOK, map[string]any{
		"tiles": []string{},
		"total": 0,
	})
}
