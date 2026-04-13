package handlers

import (
	"encoding/json"
	"net/http"
)

type ScoutChatRequest struct {
	Message     string `json:"message"`
	Personality string `json:"personality"` // explorer, supporter, navigator
	Context     struct {
		Neighborhood  string  `json:"neighborhood"`
		CoveragePC    float64 `json:"coverage_percent"`
		Pace          string  `json:"pace"` // walk, run
		Weather       string  `json:"weather"`
		TilesCleared  int     `json:"tiles_cleared_session"`
		RoamRange     float64 `json:"roam_range_meters"`
		StreakWeeks   int     `json:"streak_weeks"`
	} `json:"context"`
}

type ScoutChatResponse struct {
	Reply          string `json:"reply"`
	RemainingChats int    `json:"remaining_chats"` // -1 for premium (unlimited)
}

// POST /api/v1/scout/chat
func ScoutChat(w http.ResponseWriter, r *http.Request) {
	var req ScoutChatRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	if req.Message == "" {
		respondError(w, http.StatusBadRequest, "empty_message", "Message cannot be empty")
		return
	}

	// TODO: Check daily chat limit (5 free, unlimited premium)
	// TODO: Build system prompt based on personality + context
	// TODO: Call OpenRouter API with Llama 3.1 8B
	resp := ScoutChatResponse{
		Reply:          "I'm Scout! I'll be ready to chat once the AI service is connected.",
		RemainingChats: 5,
	}
	respondJSON(w, http.StatusOK, resp)
}
