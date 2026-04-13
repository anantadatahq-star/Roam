# Roam

**A voice-first walking companion for overworked adults who feel stuck inside.**

Open the app, meet Echo, and rediscover your city.

*Not a fitness app. Not a meditation app. A friend on a walk.*

---

## What is Roam?

Roam is an iOS app that combines **fog-of-war map exploration** with a **voice AI companion** called Echo. As you walk, the map reveals itself — streets you've never visited clear from fog, and streets you return to deepen from cool teal to warm gold on a living heat map.

Echo walks with you. It speaks out loud through your phone speaker — short, warm observations about the neighborhood, the weather, or just the fact that you're outside. You can talk back via the microphone, or just be quiet together.

### Built for

- [UW iStartup Launch Sprint 2026](https://foster.uw.edu/centers/buerk-ctr-entrepreneurship/)
- Seattle, WA (MVP geo-scope)

---

## Features

### Echo — Your Walking Companion
- **Voice-first**: Echo speaks out loud via text-to-speech, listens via speech recognition
- **Context-aware**: Knows your neighborhood, the weather, time of day, how many new streets you've explored
- **Proactive**: Greets you when you start walking, comments when you enter a new neighborhood, mentions unexplored streets nearby
- **Strict personality rules**: Never mentions fitness/steps/calories, never says "good job", never gives advice, never mentions being AI. Short sentences. Dry humor. Like a real friend.
- **Powered by** Llama 3.3 70B Instruct via [OpenRouter](https://openrouter.ai)

### The Map
- **Fog-of-war**: Unexplored areas are covered in dark fog
- **Heat map**: Visited streets show a gradient from cool teal (new) to warm gold (well-walked)
- **30m tile grid**: GPS coordinates mapped to a grid consistent between client and server
- **Animated clearing**: New tiles fade in over 500ms
- **37 Seattle neighborhoods**: Bundled GeoJSON with point-in-polygon detection

### Retention Mechanics
- **Roam Range**: An expanding circle showing the farthest point you've walked from home. Only grows, never resets.
- **Exploration Streaks**: Weekly — walk at least once per week. Pauses on missed weeks instead of breaking.
- **Neighborhood Milestones**: Celebrated at 25%, 50%, 75%, 100% coverage per neighborhood.
- **Terra Incognita Alerts**: Echo mentions unexplored clusters of streets nearby during walks.

### Smart Tracking
- **Passive activity detection**: CoreMotion watches for walking. Auto-starts a session after 15 seconds of confirmed walking. Auto-stops after 2 minutes stationary.
- **Active GPS tracking**: 10m accuracy, 5m distance filter, background location enabled.
- **Battery-conscious**: Passive monitoring uses significant location changes (low power). Active tracking only runs during walks.

### Other
- **60-second onboarding**: No signup, no login, no password. Anonymous ID. Walking in under a minute.
- **Activity history**: Every walk recorded with distance, duration, tiles cleared, and GPS route.
- **Walk detail view**: Tap any walk to see the route drawn on a map with stats.
- **Weather integration**: Open-Meteo API (free, no key) provides Echo with current conditions.
- **Local notifications**: Daily reminders in Echo's voice, streak saver nudges, post-walk follow-ups.
- **Roam+ paywall**: Premium subscription UI ($29.99/year or $4.99/month) for unlimited Echo, groups, map export, custom themes.
- **Groups**: Create walking groups, invite by username, view member stats (UI complete, backend sync pending).
- **Customizable theme**: Dark + amber palette, font picker, fog opacity slider, chattiness control.

---

## Architecture

```
Roam/
├── Roam/                          # iOS app (SwiftUI, iOS 17+)
│   ├── App/                       # Entry point, ContentView, tab bar
│   ├── Models/                    # Activity, Group, User + Echo personality
│   ├── Services/
│   │   ├── AI/                    # EchoService, EchoProactive, OpenRouterClient
│   │   ├── Fog/                   # FogStore, FogOverlay, TileGrid, NeighborhoodService
│   │   ├── Location/              # LocationManager, PassiveActivityDetector
│   │   ├── Network/               # APIClient (async/await, JWT)
│   │   ├── Storage/               # LocalStore (SQLite)
│   │   └── Voice/                 # VoiceService (TTS + STT)
│   ├── Theme/                     # RoamTheme, ThemeManager (fully customizable)
│   ├── Views/
│   │   ├── Map/                   # FogMapView, MapTabView, CoverageSheet
│   │   ├── Scout/                 # EchoOrbView, ScoutTabView (Echo tab)
│   │   ├── Activity/              # ActivityTabView, WalkDetailView
│   │   ├── Profile/               # ProfileTabView (stats, Roam Range, streaks)
│   │   ├── Onboarding/            # 4-step onboarding flow
│   │   ├── Groups/                # GroupsView, CreateGroup, GroupDetail
│   │   └── Settings/              # SettingsView, PaywallView
│   └── Resources/                 # seattle_neighborhoods.json (216 KB)
│
├── Backend/                       # Go API server
│   ├── cmd/server/                # main.go — HTTP server, router, middleware
│   ├── internal/
│   │   ├── config/                # Environment-based config
│   │   ├── database/              # PostgreSQL/PostGIS connection
│   │   ├── handlers/              # Auth, Fog, Activities, Groups, Scout, Neighborhoods
│   │   ├── middleware/            # JWT auth, CORS, structured logging
│   │   └── services/              # AuthService (JWT), FogService (tile math), PubSubService (Redis)
│   ├── migrations/                # SQL up/down migrations
│   ├── scripts/                   # setup.sh, seed_neighborhoods.go
│   ├── api/                       # OpenAPI 3.1 spec
│   └── Dockerfile
│
├── docker-compose.yml             # PostGIS + Redis + API
└── project.yml                    # XcodeGen config
```

### Tech Stack

| Layer | Technology |
|---|---|
| iOS | SwiftUI, MapKit, Core Location, CoreMotion, AVFoundation, Speech |
| AI | Llama 3.3 70B Instruct via OpenRouter |
| Backend | Go 1.24, net/http (stdlib router) |
| Database | PostgreSQL 16 + PostGIS 3.4 |
| Real-time | Redis 7 (pub/sub) + WebSockets (gorilla/websocket) |
| Auth | JWT (golang-jwt/jwt/v5) |
| Weather | Open-Meteo (free, no API key) |
| Maps | Apple MapKit (free, native) |
| Infra | Docker Compose |

---

## Getting Started

### Prerequisites

- **macOS 14+ (Sonoma)** with Xcode 15.4
- **iPhone** running iOS 17+ (simulator works but voice features are limited)
- **Docker Desktop** (for backend)
- **Go 1.22+** (for backend development)
- **OpenRouter API key** ([openrouter.ai](https://openrouter.ai)) — for Echo's AI

### 1. Clone and open

```bash
git clone <repo-url>
cd Roam
open Roam.xcodeproj
```

### 2. Start the backend

```bash
docker compose up -d                   # Start PostGIS + Redis
cd Backend && ./scripts/setup.sh       # Run migrations + seed neighborhoods
go run ./cmd/server                    # Start API on :8080
```

### 3. Download data files (not in git due to size)

```bash
# Seattle neighborhoods GeoJSON (12 MB)
mkdir -p Backend/data
curl -sL "https://raw.githubusercontent.com/seattleio/seattle-boundaries-data/master/data/neighborhoods.geojson" \
  -o Backend/data/seattle_neighborhoods.geojson

# XcodeGen 2.41 (pinned for Xcode 15.4 compatibility)
mkdir -p tools
curl -sL https://github.com/yonaskolb/XcodeGen/releases/download/2.41.0/xcodegen.zip -o /tmp/xcodegen.zip
cd /tmp && unzip -oq xcodegen.zip && cp xcodegen/bin/xcodegen /path/to/Roam/tools/
```

### 4. Configure API key

On the device/simulator:
1. Open the app → Profile tab → Settings (gear icon)
2. Echo section → **OpenRouter API Key**
3. Paste your key → Save

### 5. Run on device

- In Xcode, select your iPhone from the device dropdown
- ⌘R to build and run
- Go through the onboarding (4 steps)
- Tap **Start walking** on the map — Echo will greet you

---

## Environment Variables (Backend)

| Variable | Default | Description |
|---|---|---|
| `PORT` | `8080` | API server port |
| `ENVIRONMENT` | `dev` | dev / staging / prod |
| `DB_HOST` | `localhost` | PostgreSQL host |
| `DB_PORT` | `5432` | PostgreSQL port |
| `DB_USER` | `roam` | Database user |
| `DB_PASSWORD` | `roam` | Database password |
| `DB_NAME` | `roam` | Database name |
| `REDIS_HOST` | `localhost` | Redis host |
| `REDIS_PORT` | `6379` | Redis port |
| `JWT_SECRET` | `dev-secret-change-in-prod` | HMAC secret for JWT signing |
| `OPENROUTER_API_KEY` | *(none)* | Required for Echo AI |
| `AI_MODEL` | `meta-llama/llama-3.3-70b-instruct` | OpenRouter model ID |

See `Backend/.env.example` for a full template.

---

## API

Full OpenAPI 3.1 spec at [`Backend/api/openapi.yaml`](Backend/api/openapi.yaml).

### Key endpoints

| Method | Path | Description |
|---|---|---|
| `POST` | `/api/v1/auth/anonymous` | Create anonymous session |
| `POST` | `/api/v1/auth/signup` | Upgrade to full account |
| `POST` | `/api/v1/fog/clear` | Clear fog tiles from GPS points |
| `GET` | `/api/v1/fog/coverage` | Coverage stats by neighborhood |
| `GET` | `/api/v1/fog/tiles` | All cleared tile coordinates |
| `POST` | `/api/v1/scout/chat` | Send message to Echo |
| `GET` | `/api/v1/neighborhoods` | Seattle neighborhood boundaries |
| `GET` | `/api/v1/ws/group/{id}` | WebSocket for real-time group fog sync |

---

## Echo's Rules

Echo follows strict personality rules (enforced via LLM system prompt):

**Never:**
- Mention exercise, fitness, steps, calories, or health
- Say "good for you", "great job", or any praise for walking
- Give advice or sound like therapy
- Mention being an AI or anything technical
- Use emojis or exclamation marks

**Always:**
- Short sentences (5–15 words)
- Warm, curious, low-energy — like a real friend
- Dry humor through observations, not jokes
- Ask about concrete things (what you ate, where you turned)
- Use "we" not "you" — Echo is on the walk together

---

## Project Status

### Complete
- Full iOS app with 4 tabs (Map, Walks, Echo, Profile)
- Echo voice AI (proactive + reactive, two-way voice)
- Fog-of-war map with heat map overlay
- 37 Seattle neighborhoods with detection + coverage
- Activity recording with route and detail view
- Retention: Roam Range, streaks, milestones
- Passive activity detection (auto-start walks)
- Weather integration
- Onboarding flow
- Local notifications
- Roam+ paywall UI
- Groups UI
- Go backend with auth, fog engine, PostGIS, Redis, WebSocket

### Pending
- Backend deployment (Fly.io / Railway)
- Real group fog sync (WebSocket active, needs deployment)
- StoreKit 2 purchase flow (paywall UI done)
- Apple Sign In integration
- Android version

---

## License

This project is part of the UW iStartup Launch Sprint 2026 program.
