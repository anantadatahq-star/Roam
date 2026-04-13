package middleware

import (
	"context"
	"net/http"
	"strings"

	"github.com/roamapp/backend/internal/services"
)

type contextKey string

const UserIDKey contextKey = "user_id"
const IsPremiumKey contextKey = "is_premium"

// Auth middleware validates JWT and injects user info into context
func Auth(authService *services.AuthService) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			authHeader := r.Header.Get("Authorization")
			if authHeader == "" {
				http.Error(w, `{"error":"missing authorization header","code":"unauthorized"}`, http.StatusUnauthorized)
				return
			}

			token := strings.TrimPrefix(authHeader, "Bearer ")
			if token == authHeader {
				http.Error(w, `{"error":"invalid authorization format","code":"unauthorized"}`, http.StatusUnauthorized)
				return
			}

			claims, err := authService.ValidateAccessToken(token)
			if err != nil {
				http.Error(w, `{"error":"invalid or expired token","code":"unauthorized"}`, http.StatusUnauthorized)
				return
			}

			ctx := context.WithValue(r.Context(), UserIDKey, claims.UserID)
			ctx = context.WithValue(ctx, IsPremiumKey, claims.IsPremium)
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

// GetUserID extracts user ID from request context
func GetUserID(r *http.Request) string {
	if id, ok := r.Context().Value(UserIDKey).(string); ok {
		return id
	}
	return ""
}

// GetIsPremium extracts premium status from request context
func GetIsPremium(r *http.Request) bool {
	if v, ok := r.Context().Value(IsPremiumKey).(bool); ok {
		return v
	}
	return false
}
