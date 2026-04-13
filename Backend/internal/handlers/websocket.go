package handlers

import (
	"log/slog"
	"net/http"

	"github.com/gorilla/websocket"
	"github.com/roamapp/backend/internal/services"
)

var upgrader = websocket.Upgrader{
	ReadBufferSize:  1024,
	WriteBufferSize: 1024,
	CheckOrigin: func(r *http.Request) bool {
		return true // Allow all origins in dev
	},
}

type WSHandler struct {
	pubsub *services.PubSubService
	auth   *services.AuthService
}

func NewWSHandler(pubsub *services.PubSubService, auth *services.AuthService) *WSHandler {
	return &WSHandler{pubsub: pubsub, auth: auth}
}

// GET /api/v1/ws/group/{id}?token=<jwt>
func (h *WSHandler) GroupFogSync(w http.ResponseWriter, r *http.Request) {
	// Auth via query param (WebSocket can't use headers)
	token := r.URL.Query().Get("token")
	if token == "" {
		http.Error(w, "missing token", http.StatusUnauthorized)
		return
	}

	claims, err := h.auth.ValidateAccessToken(token)
	if err != nil {
		http.Error(w, "invalid token", http.StatusUnauthorized)
		return
	}

	groupID := r.PathValue("id")
	if groupID == "" {
		http.Error(w, "missing group ID", http.StatusBadRequest)
		return
	}

	// Upgrade to WebSocket
	conn, err := upgrader.Upgrade(w, r, nil)
	if err != nil {
		slog.Error("websocket upgrade failed", "error", err)
		return
	}
	defer conn.Close()

	slog.Info("websocket connected",
		"user_id", claims.UserID,
		"group_id", groupID,
	)

	// Subscribe to group fog updates
	ctx := r.Context()
	updates, cleanup := h.pubsub.SubscribeToGroup(ctx, groupID)
	defer cleanup()

	// Read pump (handles client disconnect)
	done := make(chan struct{})
	go func() {
		defer close(done)
		for {
			_, _, err := conn.ReadMessage()
			if err != nil {
				if websocket.IsUnexpectedCloseError(err, websocket.CloseGoingAway, websocket.CloseNormalClosure) {
					slog.Error("websocket read error", "error", err)
				}
				return
			}
		}
	}()

	// Write pump — forward fog updates to client
	for {
		select {
		case update, ok := <-updates:
			if !ok {
				return
			}
			// Don't echo user's own updates back
			if update.UserID == claims.UserID {
				continue
			}
			if err := conn.WriteJSON(update); err != nil {
				slog.Error("websocket write error", "error", err)
				return
			}
		case <-done:
			return
		}
	}
}
