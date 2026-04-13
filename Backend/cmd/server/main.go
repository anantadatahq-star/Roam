package main

import (
	"context"
	"fmt"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/roamapp/backend/internal/config"
	"github.com/roamapp/backend/internal/database"
	"github.com/roamapp/backend/internal/handlers"
	"github.com/roamapp/backend/internal/middleware"
	"github.com/roamapp/backend/internal/services"
)

func main() {
	// Structured logging
	logger := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{
		Level: slog.LevelInfo,
	}))
	slog.SetDefault(logger)

	// Load config
	cfg := config.Load()
	slog.Info("starting Roam API server",
		"port", cfg.Server.Port,
		"env", cfg.Server.Environment,
	)

	// Connect to database
	db, err := database.Connect(cfg.Database)
	if err != nil {
		slog.Error("failed to connect to database", "error", err)
		os.Exit(1)
	}
	defer db.Close()

	// Connect to Redis
	pubsub, err := services.NewPubSubService(cfg.Redis)
	if err != nil {
		slog.Warn("Redis not available — group sync disabled", "error", err)
		pubsub = nil
	} else {
		defer pubsub.Close()
	}

	// Initialize services
	authService := services.NewAuthService(db, cfg.Auth)
	fogService := services.NewFogService(db)

	// Initialize handlers
	authHandler := handlers.NewAuthHandler(authService)
	fogHandler := handlers.NewFogHandler(fogService)

	var wsHandler *handlers.WSHandler
	if pubsub != nil {
		wsHandler = handlers.NewWSHandler(pubsub, authService)
	}

	// Build router
	mux := buildRouter(cfg, authService, authHandler, fogHandler, wsHandler)

	// Apply middleware
	handler := middleware.Logger(
		middleware.CORS(cfg.Server.AllowOrigins)(mux),
	)

	// Create server
	srv := &http.Server{
		Addr:         fmt.Sprintf(":%d", cfg.Server.Port),
		Handler:      handler,
		ReadTimeout:  15 * time.Second,
		WriteTimeout: 15 * time.Second,
		IdleTimeout:  60 * time.Second,
	}

	// Graceful shutdown
	go func() {
		if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			slog.Error("server failed", "error", err)
			os.Exit(1)
		}
	}()

	slog.Info("server started", "addr", srv.Addr)

	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit

	slog.Info("shutting down server...")
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	if err := srv.Shutdown(ctx); err != nil {
		slog.Error("server shutdown failed", "error", err)
	}
	slog.Info("server stopped")
}

func buildRouter(cfg *config.Config, authService *services.AuthService, authHandler *handlers.AuthHandler, fogHandler *handlers.FogHandler, wsHandler *handlers.WSHandler) *http.ServeMux {
	mux := http.NewServeMux()

	// Auth middleware wrapper for protected routes
	protect := middleware.Auth(authService)

	// Health (public)
	mux.HandleFunc("GET /health", handlers.HealthCheck)

	// Auth (public)
	mux.HandleFunc("POST /api/v1/auth/anonymous", authHandler.AnonymousAuth)
	mux.HandleFunc("POST /api/v1/auth/signup", authHandler.SignUp)
	mux.HandleFunc("POST /api/v1/auth/refresh", authHandler.RefreshToken)

	// Fog (protected)
	mux.Handle("POST /api/v1/fog/clear", protect(http.HandlerFunc(fogHandler.ClearFog)))
	mux.Handle("GET /api/v1/fog/coverage", protect(http.HandlerFunc(fogHandler.GetCoverage)))
	mux.Handle("GET /api/v1/fog/tiles", protect(http.HandlerFunc(fogHandler.GetFogTiles)))

	// Activities (protected)
	mux.Handle("POST /api/v1/activities", protect(http.HandlerFunc(handlers.CreateActivity)))
	mux.Handle("GET /api/v1/activities", protect(http.HandlerFunc(handlers.ListActivities)))
	mux.Handle("GET /api/v1/activities/{id}", protect(http.HandlerFunc(handlers.GetActivity)))

	// Groups (protected)
	mux.Handle("POST /api/v1/groups", protect(http.HandlerFunc(handlers.CreateGroup)))
	mux.Handle("GET /api/v1/groups", protect(http.HandlerFunc(handlers.ListGroups)))
	mux.Handle("GET /api/v1/groups/{id}", protect(http.HandlerFunc(handlers.GetGroup)))
	mux.Handle("POST /api/v1/groups/{id}/invite", protect(http.HandlerFunc(handlers.InviteToGroup)))
	mux.Handle("GET /api/v1/groups/{id}/fog", protect(http.HandlerFunc(handlers.GetGroupFog)))

	// Scout (protected)
	mux.Handle("POST /api/v1/scout/chat", protect(http.HandlerFunc(handlers.ScoutChat)))

	// Neighborhoods (public)
	mux.HandleFunc("GET /api/v1/neighborhoods", handlers.ListNeighborhoods)

	// WebSocket (auth via query param)
	if wsHandler != nil {
		mux.HandleFunc("GET /api/v1/ws/group/{id}", wsHandler.GroupFogSync)
	}

	return mux
}
