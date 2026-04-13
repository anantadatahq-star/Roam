package handlers

import (
	"encoding/json"
	"errors"
	"net/http"

	"github.com/roamapp/backend/internal/services"
)

type AuthHandler struct {
	auth *services.AuthService
}

func NewAuthHandler(auth *services.AuthService) *AuthHandler {
	return &AuthHandler{auth: auth}
}

type AnonymousAuthRequest struct {
	DeviceID string `json:"device_id"`
}

type AnonymousAuthResponse struct {
	UserID      string `json:"user_id"`
	AccessToken string `json:"access_token"`
	ExpiresAt   string `json:"expires_at"`
}

type SignUpRequest struct {
	DeviceToken string `json:"device_token"`
	Username    string `json:"username"`
	DisplayName string `json:"display_name,omitempty"`
	AuthType    string `json:"auth_type"` // "apple" or "email"
	AuthToken   string `json:"auth_token"`
}

type AuthResponse struct {
	AccessToken  string `json:"access_token"`
	RefreshToken string `json:"refresh_token"`
	UserID       string `json:"user_id"`
	Username     string `json:"username"`
	IsPremium    bool   `json:"is_premium"`
	ExpiresAt    string `json:"expires_at"`
}

type RefreshRequest struct {
	RefreshToken string `json:"refresh_token"`
}

// POST /api/v1/auth/anonymous
func (h *AuthHandler) AnonymousAuth(w http.ResponseWriter, r *http.Request) {
	var req AnonymousAuthRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	if req.DeviceID == "" {
		respondError(w, http.StatusBadRequest, "missing_device_id", "Device ID is required")
		return
	}

	userID, tokens, err := h.auth.CreateAnonymousUser(r.Context(), req.DeviceID)
	if err != nil {
		respondError(w, http.StatusInternalServerError, "auth_failed", "Failed to create session")
		return
	}

	respondJSON(w, http.StatusCreated, AnonymousAuthResponse{
		UserID:      userID,
		AccessToken: tokens.AccessToken,
		ExpiresAt:   tokens.ExpiresAt.Format("2006-01-02T15:04:05Z"),
	})
}

// POST /api/v1/auth/signup
func (h *AuthHandler) SignUp(w http.ResponseWriter, r *http.Request) {
	var req SignUpRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	if req.Username == "" || req.DeviceToken == "" {
		respondError(w, http.StatusBadRequest, "missing_fields", "Username and device token are required")
		return
	}

	userID, tokens, err := h.auth.SignUp(r.Context(), req.DeviceToken, req.Username, req.DisplayName, req.AuthType, req.AuthToken)
	if err != nil {
		if errors.Is(err, services.ErrUsernameTaken) {
			respondError(w, http.StatusConflict, "username_taken", "Username is already taken")
			return
		}
		if errors.Is(err, services.ErrDeviceNotFound) {
			respondError(w, http.StatusNotFound, "device_not_found", "No anonymous session found for this device")
			return
		}
		respondError(w, http.StatusInternalServerError, "signup_failed", "Failed to create account")
		return
	}

	respondJSON(w, http.StatusCreated, AuthResponse{
		AccessToken:  tokens.AccessToken,
		RefreshToken: tokens.RefreshToken,
		UserID:       userID,
		Username:     req.Username,
		IsPremium:    false,
		ExpiresAt:    tokens.ExpiresAt.Format("2006-01-02T15:04:05Z"),
	})
}

// POST /api/v1/auth/refresh
func (h *AuthHandler) RefreshToken(w http.ResponseWriter, r *http.Request) {
	var req RefreshRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		respondError(w, http.StatusBadRequest, "invalid_body", "Invalid request body")
		return
	}

	tokens, err := h.auth.RefreshAccessToken(r.Context(), req.RefreshToken)
	if err != nil {
		respondError(w, http.StatusUnauthorized, "invalid_refresh", "Invalid or expired refresh token")
		return
	}

	respondJSON(w, http.StatusOK, map[string]string{
		"access_token": tokens.AccessToken,
		"expires_at":   tokens.ExpiresAt.Format("2006-01-02T15:04:05Z"),
	})
}
