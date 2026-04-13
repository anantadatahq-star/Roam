package services

import (
	"context"
	"crypto/rand"
	"database/sql"
	"encoding/hex"
	"errors"
	"fmt"
	"time"

	"github.com/golang-jwt/jwt/v5"
	"github.com/google/uuid"
	"github.com/roamapp/backend/internal/config"
	"github.com/roamapp/backend/internal/database"
)

var (
	ErrUserNotFound      = errors.New("user not found")
	ErrUsernameTaken     = errors.New("username already taken")
	ErrInvalidToken      = errors.New("invalid or expired token")
	ErrDeviceNotFound    = errors.New("device not found")
)

type AuthService struct {
	db  *database.DB
	cfg config.AuthConfig
}

type TokenPair struct {
	AccessToken  string
	RefreshToken string
	ExpiresAt    time.Time
}

type Claims struct {
	UserID    string `json:"user_id"`
	Username  string `json:"username,omitempty"`
	IsPremium bool   `json:"is_premium"`
	jwt.RegisteredClaims
}

func NewAuthService(db *database.DB, cfg config.AuthConfig) *AuthService {
	return &AuthService{db: db, cfg: cfg}
}

// CreateAnonymousUser creates a user with only a device ID (no account yet)
func (s *AuthService) CreateAnonymousUser(ctx context.Context, deviceID string) (string, *TokenPair, error) {
	// Check if device already exists
	var existingID string
	err := s.db.QueryRowContext(ctx,
		"SELECT id FROM users WHERE device_id = $1", deviceID,
	).Scan(&existingID)

	if err == nil {
		// Device exists — return existing user with new tokens
		tokens, err := s.generateTokens(existingID, "", false)
		if err != nil {
			return "", nil, err
		}
		return existingID, tokens, nil
	}
	if !errors.Is(err, sql.ErrNoRows) {
		return "", nil, fmt.Errorf("query existing device: %w", err)
	}

	// Create new anonymous user
	userID := uuid.New().String()
	_, err = s.db.ExecContext(ctx, `
		INSERT INTO users (id, device_id, auth_type)
		VALUES ($1, $2, 'anonymous')
	`, userID, deviceID)
	if err != nil {
		return "", nil, fmt.Errorf("insert anonymous user: %w", err)
	}

	tokens, err := s.generateTokens(userID, "", false)
	if err != nil {
		return "", nil, err
	}

	return userID, tokens, nil
}

// SignUp upgrades an anonymous user to a full account
func (s *AuthService) SignUp(ctx context.Context, deviceToken, username, displayName, authType, authToken string) (string, *TokenPair, error) {
	// Validate username length
	if len(username) < 3 || len(username) > 20 {
		return "", nil, fmt.Errorf("username must be 3-20 characters")
	}

	// Check username uniqueness
	var exists bool
	err := s.db.QueryRowContext(ctx,
		"SELECT EXISTS(SELECT 1 FROM users WHERE username = $1)", username,
	).Scan(&exists)
	if err != nil {
		return "", nil, fmt.Errorf("check username: %w", err)
	}
	if exists {
		return "", nil, ErrUsernameTaken
	}

	// Find anonymous user by device token
	var userID string
	err = s.db.QueryRowContext(ctx,
		"SELECT id FROM users WHERE device_id = $1", deviceToken,
	).Scan(&userID)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return "", nil, ErrDeviceNotFound
		}
		return "", nil, fmt.Errorf("find device user: %w", err)
	}

	// TODO: Validate authToken with Apple Sign In / email verification

	// Upgrade anonymous user to full account
	_, err = s.db.ExecContext(ctx, `
		UPDATE users
		SET username = $1, display_name = $2, auth_type = $3, updated_at = NOW()
		WHERE id = $4
	`, username, displayName, authType, userID)
	if err != nil {
		return "", nil, fmt.Errorf("upgrade user: %w", err)
	}

	tokens, err := s.generateTokens(userID, username, false)
	if err != nil {
		return "", nil, err
	}

	return userID, tokens, nil
}

// RefreshAccessToken generates a new access token from a valid refresh token
func (s *AuthService) RefreshAccessToken(ctx context.Context, refreshToken string) (*TokenPair, error) {
	claims, err := s.validateToken(refreshToken)
	if err != nil {
		return nil, ErrInvalidToken
	}

	// Verify user still exists
	var isPremium bool
	var username sql.NullString
	err = s.db.QueryRowContext(ctx,
		"SELECT is_premium, username FROM users WHERE id = $1", claims.UserID,
	).Scan(&isPremium, &username)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, ErrUserNotFound
		}
		return nil, fmt.Errorf("find user: %w", err)
	}

	return s.generateTokens(claims.UserID, username.String, isPremium)
}

// ValidateAccessToken parses and validates a JWT access token
func (s *AuthService) ValidateAccessToken(tokenString string) (*Claims, error) {
	return s.validateToken(tokenString)
}

// GetUserByID retrieves a user by ID
func (s *AuthService) GetUserByID(ctx context.Context, userID string) (map[string]any, error) {
	row := s.db.QueryRowContext(ctx, `
		SELECT id, device_id, username, display_name, auth_type, is_premium,
		       personality, chattiness, roam_range_meters, current_streak,
		       streak_paused, created_at
		FROM users WHERE id = $1
	`, userID)

	var (
		id, deviceID, authType, personality, chattiness sql.NullString
		username, displayName                           sql.NullString
		isPremium, streakPaused                         bool
		roamRange                                       float64
		streak                                          int
		createdAt                                       time.Time
	)

	err := row.Scan(&id, &deviceID, &username, &displayName, &authType,
		&isPremium, &personality, &chattiness, &roamRange, &streak,
		&streakPaused, &createdAt)
	if err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			return nil, ErrUserNotFound
		}
		return nil, err
	}

	return map[string]any{
		"id":                id.String,
		"username":          username.String,
		"display_name":      displayName.String,
		"is_premium":        isPremium,
		"personality":       personality.String,
		"chattiness":        chattiness.String,
		"roam_range_meters": roamRange,
		"current_streak":    streak,
		"streak_paused":     streakPaused,
		"created_at":        createdAt.Format(time.RFC3339),
	}, nil
}

func (s *AuthService) generateTokens(userID, username string, isPremium bool) (*TokenPair, error) {
	now := time.Now()
	accessExpiry := now.Add(time.Duration(s.cfg.TokenExpiryHours) * time.Hour)

	// Access token
	accessClaims := Claims{
		UserID:    userID,
		Username:  username,
		IsPremium: isPremium,
		RegisteredClaims: jwt.RegisteredClaims{
			ExpiresAt: jwt.NewNumericDate(accessExpiry),
			IssuedAt:  jwt.NewNumericDate(now),
			Issuer:    "roam",
		},
	}
	accessToken := jwt.NewWithClaims(jwt.SigningMethodHS256, accessClaims)
	accessStr, err := accessToken.SignedString([]byte(s.cfg.JWTSecret))
	if err != nil {
		return nil, fmt.Errorf("sign access token: %w", err)
	}

	// Refresh token (longer-lived, opaque)
	refreshBytes := make([]byte, 32)
	if _, err := rand.Read(refreshBytes); err != nil {
		return nil, fmt.Errorf("generate refresh token: %w", err)
	}
	refreshStr := hex.EncodeToString(refreshBytes)

	return &TokenPair{
		AccessToken:  accessStr,
		RefreshToken: refreshStr,
		ExpiresAt:    accessExpiry,
	}, nil
}

func (s *AuthService) validateToken(tokenString string) (*Claims, error) {
	token, err := jwt.ParseWithClaims(tokenString, &Claims{}, func(token *jwt.Token) (any, error) {
		if _, ok := token.Method.(*jwt.SigningMethodHMAC); !ok {
			return nil, fmt.Errorf("unexpected signing method: %v", token.Header["alg"])
		}
		return []byte(s.cfg.JWTSecret), nil
	})
	if err != nil {
		return nil, err
	}

	claims, ok := token.Claims.(*Claims)
	if !ok || !token.Valid {
		return nil, ErrInvalidToken
	}

	return claims, nil
}
