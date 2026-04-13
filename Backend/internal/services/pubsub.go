package services

import (
	"context"
	"encoding/json"
	"fmt"
	"log/slog"

	"github.com/redis/go-redis/v9"
	"github.com/roamapp/backend/internal/config"
)

type PubSubService struct {
	rdb *redis.Client
}

// FogUpdate is published when a user clears fog tiles
type FogUpdate struct {
	Type      string      `json:"type"`
	GroupID   string      `json:"group_id"`
	UserID    string      `json:"user_id"`
	Username  string      `json:"username"`
	Tiles     []TileCoord `json:"tiles"`
	Timestamp string      `json:"timestamp"`
}

func NewPubSubService(cfg config.RedisConfig) (*PubSubService, error) {
	rdb := redis.NewClient(&redis.Options{
		Addr:     fmt.Sprintf("%s:%d", cfg.Host, cfg.Port),
		Password: cfg.Password,
		DB:       cfg.DB,
	})

	// Test connection
	ctx := context.Background()
	if err := rdb.Ping(ctx).Err(); err != nil {
		return nil, fmt.Errorf("failed to connect to Redis: %w", err)
	}

	slog.Info("connected to Redis", "host", cfg.Host, "port", cfg.Port)
	return &PubSubService{rdb: rdb}, nil
}

// channelName returns the Redis pub/sub channel for a group
func channelName(groupID string) string {
	return fmt.Sprintf("group:%s:fog", groupID)
}

// PublishFogUpdate publishes a fog update to all subscribers of a group
func (s *PubSubService) PublishFogUpdate(ctx context.Context, update FogUpdate) error {
	data, err := json.Marshal(update)
	if err != nil {
		return fmt.Errorf("marshal fog update: %w", err)
	}

	return s.rdb.Publish(ctx, channelName(update.GroupID), data).Err()
}

// SubscribeToGroup returns a channel that receives fog updates for a group
func (s *PubSubService) SubscribeToGroup(ctx context.Context, groupID string) (<-chan FogUpdate, func()) {
	sub := s.rdb.Subscribe(ctx, channelName(groupID))
	ch := make(chan FogUpdate, 100)

	go func() {
		defer close(ch)
		for msg := range sub.Channel() {
			var update FogUpdate
			if err := json.Unmarshal([]byte(msg.Payload), &update); err != nil {
				slog.Error("failed to unmarshal fog update", "error", err)
				continue
			}
			select {
			case ch <- update:
			default:
				// Drop if channel is full (client too slow)
				slog.Warn("dropping fog update, channel full", "group_id", groupID)
			}
		}
	}()

	cleanup := func() {
		sub.Close()
	}

	return ch, cleanup
}

// Close closes the Redis connection
func (s *PubSubService) Close() error {
	return s.rdb.Close()
}
