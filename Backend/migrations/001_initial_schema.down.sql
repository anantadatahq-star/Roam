DROP TRIGGER IF EXISTS notification_settings_updated_at ON notification_settings;
DROP TRIGGER IF EXISTS users_updated_at ON users;
DROP FUNCTION IF EXISTS update_updated_at();

DROP TABLE IF EXISTS device_tokens;
DROP TABLE IF EXISTS notification_settings;
DROP TABLE IF EXISTS neighborhood_milestones;
DROP TABLE IF EXISTS group_zones;
DROP TABLE IF EXISTS group_invites;
DROP TABLE IF EXISTS group_members;
DROP TABLE IF EXISTS groups;
DROP TABLE IF EXISTS route_points;
DROP TABLE IF EXISTS activities;
DROP TABLE IF EXISTS fog_tiles;
DROP TABLE IF EXISTS neighborhoods;
DROP TABLE IF EXISTS users;

DROP EXTENSION IF EXISTS postgis;
