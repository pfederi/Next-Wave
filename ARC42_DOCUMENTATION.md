# arc42 Architecture Documentation: NextWave

Version 2.0 | December 2026 | App version 4.2.0

This document describes the NextWave system as it is on `main` in December 2026. Besides the iOS app in this repository, NextWave spans several other components: the backend `next-wave-api`, the website `nextwavewapp`, the ship map `shipvisualization`, the Android app `NextWaveAndroid` and a self-hosted Supabase instance. Wherever a part is still planned or only exists on a branch, the text says so.

---

## 1. Introduction and Goals

### 1.1 Requirements Overview

NextWave helps wakethievers and pumpfoilers find boat waves on Swiss lakes. Every passenger boat leaves a wake that riders can catch. To do that, they need to know which boat passes which station and when.

Core functions:

| Area | Function |
|---|---|
| Timetable | Boat departures and arrivals per station and day, for all Swiss lakes with scheduled boat traffic |
| Boat | Ship name per course (Lake Zurich), Albis-class filter (big boats, big waves) |
| Conditions | Weather per departure, water temperature with 2-day forecast, water level with 40-day history |
| Planning | Favorites, nearest station, map, "Best Surf Sessions" ranking, twilight phases |
| Reminders | Local notifications before a departure, iPhone and Apple Watch widgets/complications |
| Community | Wave check-ins with live counts, stats, badges, leaderboards, GPX-verified sessions (FoilMotion) |
| Partners | Links that open a station directly in the app (`nextwaveapp.ch/s/{uic}`), nearby pumpfoil docks from Foil Mates |
| Safety | Navigation rules on first launch, link to the Pumpfoilers Code of Conduct |

### 1.2 Quality Goals

| Priority | Quality goal | Motivation |
|---|---|---|
| 1 | **Reliability / graceful degradation** | The timetable must keep working when secondary sources (ship names, weather, water data, Supabase, Foil Mates) fail. |
| 2 | **Respect for data providers** | Upstream sources are free and rate-limited (transport.opendata.ch, Alplakes, Foil Mates). NextWave must not overload them and must attribute them correctly. |
| 3 | **Performance** | Departures should be visible within a few seconds of opening the app, also on a mobile connection at the lake. |
| 4 | **Maintainability by a single developer** | The system is built and operated by one person in their spare time. Operations must be cheap and low-effort. |
| 5 | **Privacy** | No accounts, no tracking. Community features work with anonymous sessions. |

### 1.3 Stakeholders

| Stakeholder | Expectation |
|---|---|
| Riders (wakethievers, pumpfoilers) | Correct departures, quick overview, useful conditions, community features |
| Developer / operator (Lakeshore Studios) | Low operating cost and effort, simple releases, few moving parts |
| Foil Mates (partner app) | Stable links into NextWave, a partner API to find the nearest station for a spot |
| Data providers (opendata.ch, ZSG, Eawag/Alplakes, BAFU via existenz.ch, OpenWeather) | Moderate request volume, attribution where the license requires it |
| Apple / Google | Compliance with App Store / Play Store guidelines |
| Pumpfoiling community (pumpfoiling.community) | Safety rules and code of conduct are visible in the app |

---

## 2. Architecture Constraints

### 2.1 Technical Constraints

| Constraint | Background |
|---|---|
| iOS 17.5+, watchOS 10.6+ | Deployment targets of the app, widget and watch targets |
| Swift 5 language mode, SwiftUI | No strict concurrency mode yet; actors are used for API clients and caches |
| One SPM dependency (`supabase-swift`) | Everything else uses Apple frameworks (MapKit, Charts, WidgetKit, WatchConnectivity, EventKit, CoreMotion, BackgroundTasks) |
| No official API for ship assignments | The ZSG publishes which ship runs which course only on its website, so the backend scrapes it with a headless browser |
| Rate limits upstream | transport.opendata.ch and Alplakes limit requests per client; Foil Mates allows 60 requests/minute per key |
| Licensing | Alplakes data is CC BY 4.0 and must be attributed ("Data: Alplakes, Eawag (CC BY 4.0)") |
| Self-hosted infrastructure | Backend, website and ship map run as containers on a single Coolify server; Supabase is self-hosted |
| Secrets not in git | The apps hold no API keys; third-party keys (OpenWeather, Foil Mates) are environment variables of next-wave-api in Coolify |

### 2.2 Organizational Constraints

| Constraint | Background |
|---|---|
| Solo developer | All development, operations and support by one person |
| Budget | Free data sources, one rented server, no paid SaaS beyond the developer accounts |
| Release channels | iOS via Xcode Cloud and App Store Connect, Android signed locally and uploaded to Google Play |
| English only | A multi-language version (DE/FR/IT/EN) was built in 2026 and reverted; the app ships in English |

### 2.3 Conventions

- MVVM with SwiftUI, `ObservableObject` view models injected as environment objects
- Conventional commit messages (`feat:`, `fix:`, `chore:`), feature branches and pull requests into `main`
- Supabase migrations in `supabase/migrations/YYYYMMDD_name.sql`, applied manually
- Release notes in `RELEASE_NOTES.md` (published to the website) and `Next Wave/AppStoreReleaseNotes.txt` (App Store text)
- Specs and plans for larger features in `docs/superpowers/`

---

## 3. Context and Scope

### 3.1 Business Context

```mermaid
graph TB
    Rider([Rider])
    FoilMates([Foil Mates app])

    subgraph NextWave
        iOS[iOS app + widgets]
        Watch[Apple Watch app]
        Android[Android app]
        API[next-wave-api]
        Web[nextwaveapp.ch]
        ShipViz[shipvisualization]
        DB[(Supabase)]
    end

    OpenData[transport.opendata.ch]
    ZSG[ZSG ship assignments website]
    Alplakes[Alplakes / Eawag]
    BAFU[BAFU hydrology via api.existenz.ch]
    OWM[OpenWeather]
    FMAPI[Foil Mates partner API]

    Rider --> iOS
    Rider --> Watch
    Rider --> Android
    FoilMates -- "nearest station" --> API
    FoilMates -- "station link" --> Web
    Web -- "opens" --> iOS

    iOS --> OpenData
    Watch --> OpenData
    iOS --> API
    iOS --> DB
    iOS --> Web
    API --> ZSG
    API --> Alplakes
    API --> BAFU
    API --> OWM
    API --> FMAPI
    ShipViz --> OpenData
    ShipViz --> API
    Web --> DB
```

| Partner | Input to NextWave | Output from NextWave |
|---|---|---|
| Rider | Station selection, favorites, settings, check-ins, GPX files | Departures, conditions, notifications, widgets, stats |
| transport.opendata.ch | Stationboard (departures/arrivals), connections | – |
| ZSG website (`einsatzderschiffe.zsg.ch`) | Ship per course for the next 7 days | – |
| Alplakes (Eawag) | Simulated surface temperature and 2-day forecast per lake | Attribution in the app |
| BAFU hydrology (via `api.existenz.ch`) | Current lake levels | – |
| OpenWeather | Weather forecast per station | – |
| Foil Mates | Nearby pumpfoil docks (partner API) | Nearest-station lookup (partner API), station links |
| Supabase (self-hosted) | Check-in counts, stats, leaderboards, water-level history, promo tiles | Check-ins, profiles, verified sessions, daily water levels |

### 3.2 Technical Context

| Interface | Protocol / format | Used by | Notes |
|---|---|---|---|
| `transport.opendata.ch/v1/stationboard`, `/v1/connections` | HTTPS, JSON | iOS app, Watch app, shipvisualization | Filtered to boats (`category == "BAT"`, `transportations[]=ship`) |
| `api.nextwaveapp.ch/ships` | HTTPS, JSON | iOS app, shipvisualization | Ship per course, 7 days, Lake Zurich |
| `api.nextwaveapp.ch/water-temperature` | HTTPS, JSON | iOS app | Lake levels (name kept for compatibility; `temperature` is always `null`) |
| `api.nextwaveapp.ch/lake-temperatures` | HTTPS, JSON | iOS app | 16 lakes, current temperature, 2-day forecast, attribution |
| `api.nextwaveapp.ch/weather` | HTTPS, JSON | iOS app | OpenWeather forecast (unchanged format) for the nearest station; the key stays on the server |
| `api.nextwaveapp.ch/foil-docks` | HTTPS, JSON | iOS app | Foil Mates docks (unchanged format) within 1 km of the nearest station; the key stays on the server |
| `api.nextwaveapp.ch/v1/stations/nearest` | HTTPS, JSON, Bearer key | Partners (Foil Mates) | Nearest station within 2 km and its app link |
| `nextwaveapp.ch/s/{uic}` | Universal Link / App Link | Partners, shared links | Opens the station in the app, otherwise a download page |
| `nextwaveapp.ch/.well-known/apple-app-site-association` | JSON | iOS | Paths `/s/*` and `/p` |
| `nextwaveapp.ch/.well-known/assetlinks.json` | JSON | Android | Built from `ANDROID_APP_SHA256` |
| `www.nextwaveapp.ch/api/promo-tiles.json` | HTTPS, JSON | iOS app, Android app | Promo/info tiles from Supabase |
| `foilmates.com/api/partner/docks/nearby` | HTTPS, JSON, `X-Api-Key` | next-wave-api | Up to 10 docks, sorted by distance; key in Coolify (`FOILMATES_API_KEY`) |
| `api.openweathermap.org/data/2.5/forecast` | HTTPS, JSON | next-wave-api | API key in Coolify (`OPENWEATHER_API_KEY`) |
| Supabase (`nextwaveapp.db.lakeshorestudios.ch`) | PostgREST, RPC, Realtime (WebSocket) | iOS app, Android app, website | Anonymous auth, row-level security |
| OSM / OpenSeaMap tiles | HTTPS, PNG | iOS map | Base map and boat routes |
| `shipvisualization.nextwaveapp.ch/api/passings` | HTTPS, JSON | iOS app (planned, release 4.3.0) | Boats passing an arbitrary point (`/p` links) |

---

## 4. Solution Strategy

| Goal | Approach |
|---|---|
| Reliability | The timetable comes straight from transport.opendata.ch. Everything else is optional: each secondary source fails on its own and the UI hides the affected element or falls back to a simpler source. |
| Respect for data providers | Fragile or rate-limited sources (ZSG scraping, Alplakes, BAFU) are fetched only by the backend, on a schedule, and served to all clients from a file cache. Apps make one request per source instead of one per lake. |
| Performance | Parallel loading on app start, in-memory caches in actors, request de-duplication, `URLCache` (50 MB memory / 100 MB disk), stale-while-revalidate in the backend. |
| Low operating effort | Native SwiftUI app with a single dependency; small Next.js services on one Coolify server with auto-deploy from `main`; Supabase for everything that needs a database. |
| Privacy | Anonymous Supabase sessions, no accounts, no analytics SDK. Location is used on the device to find the nearest station and is not sent to NextWave services. |
| Partner integration | A stable link format (`nextwaveapp.ch/s/{uic}`, UIC = official station number) plus a small authenticated partner API that maps coordinates to a station link. |

### 4.1 Technology Decisions

| Area | Technology | Why |
|---|---|---|
| iOS / watchOS UI | SwiftUI, WidgetKit, WatchConnectivity | Native, one code base for app, widgets and watch |
| iOS architecture | MVVM, actors for API clients | Clear separation, thread-safe caches |
| Community backend | Supabase (self-hosted): Postgres, RLS, RPC, Realtime, pg_cron | Database, auth and realtime without own server code |
| Aggregation backend | Next.js 14 (app router, route handlers only), TypeScript, Puppeteer + cheerio | Small JSON API, headless Chromium for the ZSG scraper |
| Website | Next.js 14, Tailwind | Marketing site, deep-link endpoints, small APIs |
| Ship map | Next.js 15, React 19, Leaflet/MapLibre | Live boat positions interpolated from timetables |
| Android | Kotlin, Jetpack Compose, MVVM, Retrofit | Native Android app with a subset of the iOS features |
| Hosting | Coolify on a single server (Railpack builds), Xcode Cloud, Google Play | Cheap, self-managed, auto-deploy |

### 4.2 Architecture Patterns

- **MVVM** in the apps: views bind to `@Published` state of view models; view models call API clients and services.
- **Backend-for-frontend for fragile sources:** `next-wave-api` turns scraping and rate-limited APIs into stable, cached JSON endpoints.
- **Stale-while-revalidate:** the backend answers from its cache immediately and refreshes in the background when the cache is stale.
- **Graceful degradation:** every optional data source has a defined fallback (see 8.2).
- **Shared container:** app, widgets and watch exchange data through the App Group `group.com.federi.Next-Wave`.

---

## 5. Building Block View

### 5.1 Level 1: System Overview

```mermaid
graph TB
    subgraph Clients
        iOS[iOS app<br/>this repo]
        Widgets[iPhone widgets]
        Watch[Watch app + complications]
        Android[Android app<br/>NextWaveAndroid]
    end

    subgraph "Coolify server"
        API[next-wave-api<br/>api.nextwaveapp.ch]
        Web[nextwavewapp<br/>nextwaveapp.ch]
        ShipViz[shipvisualization<br/>shipvisualization.nextwaveapp.ch]
    end

    DB[(Supabase<br/>self-hosted)]
    Legacy[vesseldata-api.vercel.app<br/>legacy]

    iOS --> API
    iOS --> DB
    iOS --> Web
    Widgets -. App Group .- iOS
    Watch -. WatchConnectivity .- iOS
    Android --> DB
    Android --> Legacy
    Web --> DB
    Web --> API
    ShipViz --> API
```

| Building block | Repository | Responsibility |
|---|---|---|
| iOS app | `pfederi/Next-Wave` (this repo) | Main product: timetable, conditions, community, partner features |
| iPhone widgets | this repo (`NextWaveWidget/`) | Next departures of favorites, no network access of their own |
| Watch app + complications | this repo (`Next Wave Watch Watch App/`, `NextWaveWatchWidgetExtension/`) | Favorites' departures on the wrist; loads departures itself |
| Android app | `pfederi/NextWaveAndroid` | Subset of the iOS features (no widgets, notifications or map) |
| next-wave-api | `pfederi/next-wave-api` | Ships, water levels, lake temperatures, partner API |
| nextwavewapp | `pfederi/nextwavewapp` | Website, universal/app link files, station link pages, promo tiles, release notes |
| shipvisualization | `pfederi/shipvisualization` | Live map of boat positions on 18 lakes and rivers, passings API |
| Supabase | self-hosted | Check-ins, gamification, verified sessions, water-level history, promo tiles |
| vesseldata-api (legacy) | – | Old Vercel deployment, still used by the released Android app; to be switched off |

### 5.2 Level 2: iOS App

```mermaid
graph TB
    subgraph Views
        Content[ContentView<br/>NavigationStack]
        Departures[DeparturesListView<br/>DepartureRowView]
        Map[MapView]
        Stats[StatsView]
        Settings[SettingsView]
    end

    subgraph ViewModels
        LakeVM[LakeStationsViewModel]
        ScheduleVM[ScheduleViewModel]
        AppSettings[AppSettings]
        Checkin[CheckinStore]
        StatsStore[StatsStore]
        Analytics[WaveAnalyticsViewModel]
        GPX[GPXImportCoordinator]
    end

    subgraph API
        Transport[TransportAPI]
        Vessel[VesselAPI]
        MeteoNews[MeteoNewsAPI<br/>water levels]
        Alplakes[AlplakesAPI]
        Weather[WeatherAPI]
        Docks[FoilDocksAPI]
        Promo[PromoTileAPI]
        Supa[SupabaseManager<br/>CheckinAPI, StatsAPI,<br/>VerifiedRidesAPI, WaterLevelHistoryAPI]
    end

    subgraph Services
        Parser[GPXParser]
        Matcher[WaveMatcher]
        Metrics[SessionMetrics]
    end

    Shared[SharedDataManager<br/>App Group]

    Content --> LakeVM
    Departures --> ScheduleVM
    Stats --> StatsStore
    LakeVM --> Transport
    LakeVM --> MeteoNews
    LakeVM --> Alplakes
    Departures --> Docks
    LakeVM --> Promo
    ScheduleVM --> Vessel
    ScheduleVM --> Weather
    Checkin --> Supa
    StatsStore --> Supa
    Analytics --> Supa
    GPX --> Parser
    GPX --> Matcher
    GPX --> Metrics
    GPX --> Supa
    LakeVM --> Shared
```

| Folder | Content |
|---|---|
| `Next Wave/NextWaveApp.swift` | App entry: URL cache, notification delegate, background tasks, environment objects, preloading, deep links, `.gpx` import |
| `Next Wave/Views/` | SwiftUI screens and components |
| `Next Wave/ViewModels/` | View models (see table below) |
| `Next Wave/API/` | One client per external source, mostly actors with their own cache |
| `Next Wave/Models/` | Codable models, `FavoriteStationsManager`, `SunTimeService`, lake reference levels |
| `Next Wave/Services/` | GPX parsing, matching rides to boats, session metrics, geo math |
| `Next Wave/Utilities/` | Helpers, e.g. the flip gesture detector |
| `Next Wave/Data/` | Bundled `stations.json` (lakes and stations with UIC and coordinates), `schedule_periods.json` |
| `Next Wave/Shared/` | `SharedDataManager` for the App Group |

| View model | Responsibility |
|---|---|
| `LakeStationsViewModel` | Lakes and stations, selected station and date, departures, nearest station, water temperature and levels, promo tiles, midnight refresh |
| `ScheduleViewModel` | Turns departures into wave events, ship names, sun times, weather per wave, notifications, Albis-class filter |
| `AppSettings` | All toggles and the theme |
| `CheckinStore` | Check-ins and live counts (Supabase Realtime) |
| `StatsStore` | Stats, badges, leaderboards, verified stats |
| `WaveAnalyticsViewModel` | Session ranking, water-level history |
| `GPXImportCoordinator` | GPX import, matching to boats, upload of verified sessions |

### 5.3 Level 2: next-wave-api

| Route | Module | Upstream | Cache |
|---|---|---|---|
| `GET /ships` | `lib/scraper.ts`, `lib/cache.ts` | File cache written by `/ships/refresh` | `/app/cache/ships.json`; 503 if empty |
| `POST /ships/refresh` | Puppeteer + cheerio | `einsatzderschiffe.zsg.ch`, 7 days | Triggered daily by a Coolify cron job; protected by a secret |
| `GET /water-temperature` | water levels | `api.existenz.ch/apiv1/hydro/latest` (BAFU), one station per lake | File cache, 1 h, falls back to the last cache |
| `GET /lake-temperatures` | `lib/lake-temperatures.ts` | `alplakes-api.eawag.ch` (Simstrat), one request per lake, 2 s apart | File cache, 3 h, stale-while-revalidate, stops on HTTP 429 |
| `GET /weather` | `lib/weather.ts`, stations | `api.openweathermap.org/data/2.5/forecast` for the nearest station (2 km), key on the server | In memory, 30 min per station, last forecast (up to 6 h) on errors |
| `GET /foil-docks` | `lib/foil-docks.ts`, stations | `foilmates.com/api/partner/docks/nearby` for the nearest station (2 km), 1 km radius, key on the server | In memory, 6 h per station (Foil Mates' limit), never older |
| `GET /v1/stations/nearest` | `lib/partner-auth.ts`, stations | Bundled `data/stations.json` | `Cache-Control: private, max-age=86400` |

Partner keys have the form `nw_<partner>_<random>`. Only their SHA-256 hashes are stored (environment variable `PARTNER_API_KEYS`). Keys are created with `npm run create-api-key -- <partner>`. The partner documentation is in `docs/partner-api.md`.

### 5.4 Level 2: Website (nextwavewapp)

| Part | Responsibility |
|---|---|
| Marketing pages | Home, privacy, supporters, release notes (from a public GitHub Gist), embedded ship map |
| `/.well-known/apple-app-site-association` | Universal links for `/s/*` and `/p` (app ID `CD7648W7NV.com.federi.Next-Wave`) |
| `/.well-known/assetlinks.json` | Android App Links, generated from `ANDROID_APP_SHA256` |
| `/s/{uic}` | Fallback page for station links when the app is not installed (store links, "open in app") |
| `/p` | Fallback page for spot links (prepared for release 4.3.0) |
| `/api/promo-tiles.json` | Active promo/info tiles from Supabase |
| Supporter and admin APIs | Buy Me a Coffee webhook, supporter list, admin dashboard for the ship cache |

### 5.5 Level 2: Widgets and Watch

| Component | Data source | Refresh |
|---|---|---|
| iPhone widgets (`NextWaveiPhoneWidget`, "Next 3") | `nextDepartures` in the App Group, written by the app for today and the next two days | Timeline; data refreshed on app background (if older than 30 min), by the `com.nextwave.widget-refresh` background task and on favorite changes |
| Watch app | Favorites and settings from the iPhone via WatchConnectivity; departures directly from transport.opendata.ch | Timers in `WatchViewModel` |
| Watch complications | Watch App Group | Every 5 minutes |

---

## 6. Runtime View

### 6.1 App Start and Departures

```mermaid
sequenceDiagram
    participant User
    participant App as NextWaveApp
    participant LakeVM as LakeStationsViewModel
    participant Transport as transport.opendata.ch
    participant API as api.nextwaveapp.ch

    User->>App: Open app
    par Preload
        App->>App: WeatherAPI preload
        App->>API: GET /water-temperature (levels)
        App->>API: GET /ships
    end
    App->>LakeVM: Load stations.json, restore favorites
    User->>LakeVM: Select station
    LakeVM->>Transport: GET /v1/stationboard (limit 420)
    Transport-->>LakeVM: Journeys
    LakeVM->>LakeVM: Filter category BAT, cache per station and date
    LakeVM-->>User: Departure list
    Note over LakeVM: Ship names, weather and sun times<br/>are added as they arrive
```

If transport.opendata.ch fails, the user sees an error message with a retry. There is no offline timetable.

### 6.2 Ship Names

1. The Coolify cron job calls `POST /ships/refresh` once a night (around 03:00 Swiss time).
2. The backend opens the ZSG page in headless Chromium, steps through 7 days and stores ship per course in `/app/cache/ships.json`.
3. `VesselAPI` in the app loads `GET /ships` once and keeps it in memory until 04:00 the next day. Parallel requests share one task.
4. `ScheduleViewModel` looks up the ship by course number. If there is none, the row simply shows no ship name.

### 6.3 Water Temperature and Water Level

```mermaid
sequenceDiagram
    participant VM as LakeStationsViewModel
    participant AL as AlplakesAPI (app)
    participant MN as MeteoNewsAPI (app)
    participant API as next-wave-api
    participant Eawag as Alplakes
    participant BAFU as api.existenz.ch
    participant DB as Supabase

    VM->>MN: Water levels
    MN->>API: GET /water-temperature
    API->>BAFU: hydro/latest (if cache > 1 h)
    API-->>MN: Levels per lake
    VM->>AL: Temperature per lake (parallel)
    AL->>API: GET /lake-temperatures (one shared request)
    API-->>AL: 16 lakes with forecast
    Note over API,Eawag: Stale cache (> 3 h): answer immediately,<br/>refresh lake by lake in the background
    API->>Eawag: point/simstrat per lake, 2 s apart
    VM->>DB: Upsert today's level per lake (once a day per device)
    VM->>DB: Read 40-day level history
```

Lakes without Alplakes data fall back to the temperature from the levels endpoint (currently none, as that field is `null`). The temperature of a future departure is taken from the forecast step closest to the departure time. The app shows the attribution "Water temperature data: Alplakes, Eawag (CC BY 4.0)" in Settings.

### 6.4 Station Link from a Partner (Foil Mates)

```mermaid
sequenceDiagram
    participant FM as Foil Mates backend
    participant API as next-wave-api
    participant User
    participant iOS as iOS
    participant Web as nextwaveapp.ch
    participant App as NextWave app

    FM->>API: GET /v1/stations/nearest?lat&lon (Bearer key)
    API-->>FM: station + url nextwaveapp.ch/s/{uic}
    User->>iOS: Tap link in Foil Mates
    alt App installed (AASA matches /s/*)
        iOS->>App: onOpenURL(https://nextwaveapp.ch/s/{uic})
        App->>App: station(withUIC:) and show departures
    else App not installed
        iOS->>Web: GET /s/{uic}
        Web-->>User: Download page with store links
    end
```

The app also handles `nextwave://station?uic=|name=&date=YYYY-MM-DD`. Widgets use this scheme to open a station on a specific date.

### 6.5 Nearby Foil Mates Docks

1. When a station is shown, the `FoilMatesDocksCard` view calls `FoilDocksAPI`, which asks `api.nextwaveapp.ch/foil-docks` for docks near the station. The server forwards the request to the Foil Mates partner API with its key (1 km radius, up to 10 docks) and caches each station for 6 hours, so all apps together stay far below Foil Mates' limit.
2. Results are cached for 6 hours per location, and parallel requests are de-duplicated, to stay well below 60 requests/minute.
3. The station view shows a compact row ("N foil docks nearby · closest X"), which opens a sheet. Each dock links to its Foil Mates page via the `url` field from the API.
4. On an error, a plain "Find nearby docks · Foil Mates" banner is shown instead. It opens the Foil Mates app (`foilmates://`) or the App Store.

The row can be switched off in Settings › Display Options.

### 6.6 Wave Check-in

1. The app makes sure there is an anonymous Supabase session (`signInAnonymously()`).
2. A check-in for a departure is upserted into `wave_checkins`, optionally with a display name from `user_profiles`.
3. `CheckinStore` subscribes to the Realtime channel `wave_checkins_live` and updates the counts per departure live.
4. pg_cron jobs archive past check-ins into `wave_history` (every 15 minutes) and clean up old rows. Stats and leaderboards come from RPCs (`user_wave_stats`, `wave_leaderboard`, `user_station_counts`, `wave_checkin_counts`).

### 6.7 GPX-Verified Session

1. The user opens a `.gpx` file (for example exported from FoilMotion) with NextWave.
2. `GPXParser` reads the track, `WaveMatcher` matches ride segments to boat passings, `SessionMetrics` computes distance (integrated from speed, not from position deltas) and other metrics.
3. The verified session is stored in `verified_sessions` (`source = "foilmotion"`) and counts towards stats and verified badges.

### 6.8 Widget Refresh

1. On going to the background (if the data is older than 30 minutes), in the background task `com.nextwave.widget-refresh` (around 17:00) and on favorite changes, `FavoriteStationsManager.loadDepartureDataForWidgets()` loads departures of all favorites for three days.
2. The result is written to `nextDepartures` in the App Group and the widget timelines are reloaded.
3. Widgets never access the network themselves.

Other background tasks: `com.nextwave.midnight` (day change) and `com.nextwave.badge-check` (about every 30 minutes, local badge notifications).

### 6.9 Boats Passing a Spot (planned, release 4.3.0)

Foil Mates docks are often not at a station. For those, `nextwaveapp.ch/p?lat=&lon=&name=` will open a sheet with the next boats passing that point. The data comes from `shipvisualization.nextwaveapp.ch/api/passings`, which computes passings from the day's timetable along the boat routes. The endpoint and the website part are live; the app part is on the branch `feature/spot-passings`. Foil Mates should only switch to `/p` links once 4.3.0 is in the App Store, because 4.2 ignores them.

---

## 7. Deployment View

### 7.1 Infrastructure

```mermaid
graph TB
    subgraph Apple
        XC[Xcode Cloud]
        ASC[App Store Connect / TestFlight]
        Store[App Store]
    end

    subgraph Google
        Play[Google Play]
    end

    subgraph "Coolify server"
        APIc[next-wave-api container<br/>Railpack, Chromium<br/>volume /app/cache]
        Webc[nextwavewapp container<br/>Railpack]
        SVc[shipvisualization container]
        Cron[Coolify cron<br/>POST /ships/refresh]
    end

    Supa[(Supabase self-hosted<br/>nextwaveapp.db.lakeshorestudios.ch)]
    Gist[GitHub Gist<br/>release notes]
    GH[GitHub repos]

    GH -- push main --> XC
    XC --> ASC --> Store
    GH -- push main, auto-deploy --> APIc
    GH -- push main, auto-deploy --> Webc
    GH -- image build --> SVc
    Cron --> APIc
    Webc --> Supa
    Webc --> Gist
```

| Node | Content | Deployment |
|---|---|---|
| Xcode Cloud | Builds and archives the iOS app (with widgets and watch app) | On push to `main`; needs no secrets or `ci_scripts` |
| App Store Connect | TestFlight and App Store releases | Submitted manually |
| Google Play | Android app | Built and signed locally, uploaded manually |
| next-wave-api | Next.js 14 on Node 22 with Chromium | Coolify, Railpack, auto-deploy from `main` (a few minutes); persistent volume `/app/cache` for all cache files |
| nextwavewapp | Next.js 14 website | Coolify, Railpack, auto-deploy from `main` |
| shipvisualization | Next.js 15 ship map | Container image built by GitHub Actions (GHCR), most likely run on Coolify from the registry (the repo also contains Nixpacks and Docker Compose setups) |
| Supabase | Postgres with RLS, RPCs, Realtime, pg_cron | Self-hosted; migrations from `supabase/migrations/` applied manually (SQL editor or psql) |
| GitHub Gist | Public release notes shown on the website | Updated by a local `post-commit` hook (`scripts/update_gist.sh`) whenever `RELEASE_NOTES.md` changes |
| vesseldata-api.vercel.app | Legacy API | No longer deployed from any repo; still called by the released Android app |

### 7.2 Release Process (iOS)

1. Feature branch, pull request, merge into `main`.
2. Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`, write `RELEASE_NOTES.md` and `AppStoreReleaseNotes.txt`. Moving notes out of `[Unreleased]` publishes them on the website at commit time.
3. Xcode Cloud builds `main`; the build appears in App Store Connect.
4. Submit for review in App Store Connect.

Order matters when the app depends on server changes: deploy the backend endpoint first, then the website (AASA changes take hours to reach devices through Apple's CDN), then release the app.

---

## 8. Cross-Cutting Concepts

### 8.1 Caching

| Data | Where | Lifetime |
|---|---|---|
| Departures | In memory per station and date, plus `URLCache` | App session |
| Ship names | App: in memory (`VesselAPI`) / server: file | App: until 04:00 next day / server: refreshed nightly |
| Water levels | App: in memory / server: file | App: 24 h, cleared on launch / server: 1 h |
| Lake temperatures | App: in memory (`AlplakesAPI`) / server: file | App: 1 h / server: 3 h, stale-while-revalidate |
| Weather | App: `URLCache` (revalidating), pressure history in memory / server: in memory per station | App: request-based / server: 30 min |
| Sun times | Computed on the device (`SolarCalculator`) | – |
| Foil Mates docks | App: in memory per location / server: in memory per station | 6 h |
| Promo tiles | In memory | 1 h |
| Widget data | App Group UserDefaults (`nextDepartures`) | 3 days of departures, refreshed as in 6.8 |
| Favorites | `favorites.json` in the App Group, backup in standard UserDefaults | Permanent |

"Clear All Cache" in Settings resets the in-memory caches.

### 8.2 Error Handling and Graceful Degradation

| Failing source | Behavior |
|---|---|
| transport.opendata.ch | Error message with retry; no departures |
| Ship names | Rows without ship name |
| Weather | Rows without weather |
| Water levels / temperatures | Card hidden; temperature falls back to the levels endpoint where available |
| Foil Mates | Generic Foil Mates banner instead of docks |
| Supabase | Community features show no counts or stats; errors are logged and ignored |
| Backend upstream (ZSG, Alplakes, BAFU) | Backend serves its last cache; on HTTP 429 from Alplakes it stops and keeps old data per lake |

### 8.3 Configuration and Secrets

- The apps contain no API keys. Weather and Foil Mates docks come through `api.nextwaveapp.ch` (`/weather`, `/foil-docks`), which holds `OPENWEATHER_API_KEY` and `FOILMATES_API_KEY`. The former `Config.swift` and `ci_scripts/ci_post_clone.sh` are gone.
- The Supabase URL and anon key are committed in `API/SupabaseConfig.swift`. The anon key is public by design; access control relies on row-level security.
- Backend secrets (refresh secret, partner key hashes, third-party API keys, cache paths) are environment variables in Coolify. Partner keys are only stored as hashes.

### 8.4 Privacy

- No user accounts. Supabase uses anonymous sessions; a display name for leaderboards is optional.
- The device location is only used on the device to find the nearest station.
- Partner requests (Foil Mates docks) send station coordinates, not the user's position.
- No analytics or tracking SDKs.

### 8.5 Respect for Data Providers

- Server-side polling with fixed intervals for Alplakes (3 h, lakes fetched one by one) and BAFU (1 h).
- The backend identifies itself with a descriptive User-Agent (`NextWaveAPI/1.0 (+https://nextwaveapp.ch)`) and an `app` parameter towards existenz.ch.
- Attribution for Alplakes in the app (Settings footer) and in the API response.
- Bot protection is respected: when meteonews.ch started blocking automated requests in December 2026, NextWave switched to the official BAFU data instead of working around it.

### 8.6 Deep Linking

| Link | Handled by | Result |
|---|---|---|
| `https://nextwaveapp.ch/s/{uic}` (also `www.`) | iOS universal link, Android App Link (branch) | Station departures for today |
| `nextwave://station?uic=…` / `name=…&date=…` | iOS URL scheme | Station on a given date (used by widgets) |
| `https://nextwaveapp.ch/p?lat&lon&name` | iOS (planned 4.3.0) | Boats passing a spot |
| `.gpx` file | iOS document type | GPX import |

The UIC number is the stable key between partners, the website, the API and the apps. All copies of `stations.json` must therefore keep correct UIC numbers.

### 8.7 Logging and Monitoring

- The apps log with `print` and a small `Logger` helper; there is no remote logging.
- shipvisualization reports errors to Sentry.
- The backend and website log to the container output in Coolify. There are no health endpoints or uptime monitoring.

### 8.8 Testing

| Component | Tests |
|---|---|
| iOS | Swift Testing, about 70 unit tests for models and services (badges, GPX parser, wave matcher, session metrics, water-level parsing, weather interpolation, Foil Mates docks, …); UI tests are used for App Store screenshots |
| next-wave-api | Jest (ts-jest), 9 test files (scraper, cache, water levels, lake temperatures, partner auth, stations) |
| shipvisualization | Vitest, 10 test files (passings, positions, routes) |
| Android | 7 JVM unit tests |
| Website | none |

There is no CI that runs tests; GitHub only runs CodeQL and GitGuardian on this repo.

### 8.9 UI Concepts

- Dark and light theme, selectable in Settings.
- Flipping the phone 180° in the station view toggles the Albis-class filter (`Utilities/ShakeDetector.swift`).
- Promo and info tiles from the website, dismissable per tile.
- Map with OpenSeaMap boat routes.
- English only.

---

## 9. Architecture Decisions

### ADR-001: SwiftUI with MVVM

- **Status:** accepted (since the first version)
- **Decision:** native SwiftUI app with view models as `ObservableObject`s and API clients as actors.
- **Consequences:** small, native code base shared with widgets and watch. Large view models (`LakeStationsViewModel`) and views (`DepartureRowView`, `iPhoneWidget.swift`) have grown and should be split.

### ADR-002: Own Backend on Coolify Instead of Vercel

- **Status:** accepted (March 2026), legacy code removed from this repo in December 2026
- **Context:** the ship scraper needs a full headless Chromium and a persistent cache; Vercel functions were limited in runtime, memory and storage.
- **Decision:** separate repository `next-wave-api`, deployed with Railpack on Coolify, cache files on a persistent volume, nightly refresh via cron.
- **Consequences:** lower cost and more control; the operator is responsible for the server. The old Vercel deployment keeps running until the Android app has switched.

### ADR-003: App Groups for Widgets and Watch

- **Status:** accepted
- **Decision:** the app writes favorites and precomputed departures into the App Group `group.com.federi.Next-Wave`; widgets only read.
- **Consequences:** widgets work without network access and stay within WidgetKit budgets. Data can be up to a few hours old.

### ADR-004: Lake Temperatures Only via the Own Backend

- **Status:** accepted (November/December 2026)
- **Context:** the app called Alplakes directly, about 50 requests per launch (two endpoints per lake, preloading, foreground reload). Alplakes answered with HTTP 429 and temperatures went missing.
- **Decision:** `next-wave-api` fetches one point forecast per lake every 3 hours, sequentially, and serves all lakes in one response with attribution. The app makes one request per hour at most.
- **Consequences:** no more rate limiting; temperature data is at most a few hours old; the lake mapping lives on the server.

### ADR-005: Water Levels from BAFU via existenz.ch

- **Status:** accepted (December 2026)
- **Context:** meteonews.ch started blocking automated requests on 17 December 2026; the backend kept serving frozen values from its cache.
- **Decision:** read official BAFU hydrology data via `api.existenz.ch` (one station per lake, hourly). Do not work around bot protection.
- **Consequences:** reliable official data; the field `temperature` in `/water-temperature` is always `null` and only kept for compatibility. The endpoint name is historical.

### ADR-006: Self-Hosted Supabase with Anonymous Auth

- **Status:** accepted (June 2026)
- **Decision:** community features (check-ins, gamification, verified sessions, water-level history, promo tiles) use a self-hosted Supabase. Clients sign in anonymously; row-level security restricts writes to the own rows; aggregations are RPCs; pg_cron archives and cleans up.
- **Consequences:** no own server code for community features and no accounts. Migrations have to be applied manually; RLS is the only access control.

### ADR-007: Station Links as Partner Contract

- **Status:** accepted (October–December 2026)
- **Decision:** partners link to `https://nextwaveapp.ch/s/{uic}`. The website serves the universal/app link files and a download page as fallback. A small partner API (`/v1/stations/nearest`) maps a spot to the nearest station link.
- **Consequences:** a stable, store-independent link format based on official station numbers. Every app release has to keep handling `/s/{uic}`.

### ADR-008: English Only

- **Status:** accepted (August 2026)
- **Decision:** the multi-language version (DE/FR/IT/EN) was reverted; the app ships in English.
- **Consequences:** less maintenance for texts and screenshots. Localization can be picked up again later.

---

## 10. Quality Requirements

### 10.1 Quality Tree

```mermaid
graph LR
    Q[Quality] --> R[Reliability]
    Q --> P[Performance]
    Q --> M[Maintainability]
    Q --> D[Data provider etiquette]
    Q --> Pr[Privacy]
    R --> R1[Timetable independent of optional sources]
    R --> R2[Backend serves last cache on upstream failure]
    P --> P1[Departures within seconds]
    P --> P2[Widgets without network]
    M --> M1[One iOS dependency]
    M --> M2[Auto-deploy, low ops effort]
    D --> D1[Server-side polling of rate-limited sources]
    D --> D2[Attribution]
    Pr --> Pr1[Anonymous sessions]
```

### 10.2 Quality Scenarios

| ID | Scenario | Expected behavior |
|---|---|---|
| QS-1 | ZSG changes its website and the scraper finds nothing | Departures still load; rows show no ship names; the backend serves the last cache |
| QS-2 | Alplakes answers with HTTP 429 | The backend stops the run and keeps the old data per lake; the app still shows temperatures |
| QS-3 | 1,000 app launches within an hour | Exactly one Alplakes refresh per 3 hours on the server; each app makes at most one temperature request |
| QS-4 | A user opens a Foil Mates link without the app installed | The website shows a download page instead of an error |
| QS-5 | Supabase is not reachable | Timetable, weather and water data keep working; community counts are missing |
| QS-6 | The user opens the app at the lake on a slow mobile connection | Departures appear first; secondary data follows asynchronously |
| QS-7 | A new release changes the AASA paths | The website is deployed well before the app release, so devices have the new AASA when the app arrives |

---

## 11. Risks and Technical Debt

### 11.1 Risks

| Risk | Impact | Mitigation |
|---|---|---|
| ZSG website changes (scraper selectors) | No ship names | Cache keeps the last data; scraper tests; ship names are optional |
| Single Coolify server | Backend, website, ship map down at the same time | Apps degrade gracefully; timetable comes from transport.opendata.ch |
| No monitoring or health endpoints | Outages or stale data go unnoticed (as with meteonews in December 2026) | Add health routes that report cache age, plus uptime checks |
| Upstream rate limits (transport.opendata.ch, Foil Mates) | Missing data | Caching, de-duplication, server-side aggregation |
| Water levels are written by clients | `lake_water_levels` contains crowd-written values without server-side validation | Move the daily level snapshot to the backend or a pg_cron job |
| Legacy Vercel API | Old Android version depends on it; its water-level endpoint returns no data anymore | Release Android with the new API, then switch off Vercel |
| Android App Links | `assetlinks.json` is empty until `ANDROID_APP_SHA256` is set | Set the variable when releasing the Android deep-link version |

### 11.2 Technical Debt

| Item | Description |
|---|---|
| Duplicated station data | `stations.json` exists in the app, the watch app, the unused `Shared/` folder, the API (`data/stations.json`) and the Android app. UIC corrections have to be made everywhere. |
| Duplicated code across targets | `SharedDataManager`, `FavoriteStation`, `TransportAPI` and `Logger` exist in several targets. |
| Large files | `iPhoneWidget.swift` (~1,650 lines), `DepartureRowView.swift` (~1,000), `SettingsView.swift`, `LakeStationsViewModel.swift` |
| Naming leftovers | `MeteoNewsAPI` loads BAFU levels; `/water-temperature` returns levels; `WaterTemperatureAPI.swift` contains an unused `WaterLevelAPI` |
| Swift 5 language mode | No strict concurrency checks yet |
| Test gaps | No tests for view models, API clients or deep links; no CI running tests |
| Unused configuration | App Group `group.com.federi.Next-Wave.widgets`, URL `nextwave://refresh-data` |
| `NSAllowsArbitraryLoads` | ATS exception in `Info.plist` that is probably no longer needed |
| Logging | About 200 `print` calls, no log levels |
| Supabase migrations | Applied manually; the Realtime publication for `wave_checkins` is not part of the migrations |
| Documentation | `README.md` and `API_DOCUMENTATION.md` still contain outdated descriptions in places |
| Android | Behind iOS (no widgets, notifications, map), no CI, old Kotlin toolchain |

---

## 12. Glossary

| Term | Definition |
|---|---|
| Wakethieving | Riding the wake of a boat (here: passenger boats) with a surfboard or foil |
| Pumpfoiling | Riding a hydrofoil board by pumping, often starting from a dock |
| Dock (Foil Mates) | A spot where pumpfoilers start, listed in the Foil Mates app |
| ZSG | Zürichsee-Schifffahrtsgesellschaft, operator of the Lake Zurich boats |
| Albis class | Large Lake Zurich boats that produce particularly good waves |
| UIC | Official station number in the Swiss public transport network (e.g. 8503660); key for station links |
| Stationboard | List of departures or arrivals at a station (transport.opendata.ch) |
| Course number | Number of a boat run, used to look up the ship |
| Alplakes | Eawag platform with lake simulations (Simstrat) and forecasts |
| BAFU | Swiss Federal Office for the Environment, source of the hydrology data |
| AASA | apple-app-site-association, the file that connects a domain to an iOS app for universal links |
| App Links | Android counterpart to universal links (`assetlinks.json`) |
| App Group | Shared container for data between the app, widgets and watch |
| RLS | Row-level security in Postgres/Supabase |
| Check-in | A rider's announcement that they will ride a specific departure |
| Verified session | A ride proven by a GPX track and matched to boat passings |
| Coolify | Self-hosted platform for deploying containers |
| Railpack | Build system used by Coolify to build containers without a Dockerfile |
| Stale-while-revalidate | Serve cached data immediately and refresh it in the background |

---

## Appendix

### A.1 Repositories

| Repository | Visibility | Content |
|---|---|---|
| `pfederi/Next-Wave` | public | iOS app, widgets, watch app, Supabase migrations, scripts, this document |
| `pfederi/next-wave-api` | private | Backend `api.nextwaveapp.ch` |
| `pfederi/nextwavewapp` | private | Website `nextwaveapp.ch` |
| `pfederi/shipvisualization` | public | Ship map `shipvisualization.nextwaveapp.ch` |
| `pfederi/NextWaveAndroid` | public | Android app |

### A.2 Project Structure (this repository)

```
Next Wave/                      iOS app
  API/                          clients per external source
  Data/                         stations.json, schedule_periods.json
  Models/  Services/  Utilities/
  Shared/                       SharedDataManager (App Group)
  ViewModels/  Views/
NextWaveWidget/                 iPhone widgets
Next Wave Watch Watch App/      watch app
NextWaveWatchWidgetExtension/   watch complications
Next WaveTests/                 unit tests (Swift Testing)
Next WaveUITests/               UI tests, screenshots
ci_scripts/                     Xcode Cloud scripts
supabase/migrations/            SQL migrations (applied manually)
scripts/                        Gist upload, screenshots, water-level backfill, consistency checks
docs/                           App Store texts, feature specs and plans
```

### A.3 Supabase Schema (from `supabase/migrations/`)

| Migration | Content |
|---|---|
| `20260616_wave_checkins` | `wave_checkins`, RLS, `wave_checkin_counts`, cleanup job |
| `20260617_wave_gamification` | `wave_history`, `user_profiles`, archive job, `user_wave_stats`, `wave_leaderboard` |
| `20260618_*` | Leaderboard self row, `user_station_counts`, `verified_sessions`, `user_verified_stats` |
| `20260625_count_verified_as_waves` | Verified sessions count as waves |
| `20260831_lake_water_levels` | `lake_water_levels`, cleanup after 60 days |
| `20261216_db_hardening` | RLS with `(select auth.uid())`, policies for authenticated users only, revoked public grants, index |

### A.4 Scripts

| Script | Purpose |
|---|---|
| `scripts/update_gist.sh` | Publishes `RELEASE_NOTES.md` (without `[Unreleased]`) to the website Gist |
| `scripts/capture_screenshots.sh`, `frame_screenshots.sh` | App Store screenshots (see `README_SCREENSHOTS.md`) |
| `scripts/check_stations_consistency.py` | Checks the copies of `stations.json` |
| `scripts/seed_water_levels.py`, `backfill_water_levels.py`, `fill_water_level_gaps.py` | Fill the water-level history |
| `scripts/debug_widget.sh` | Widget debugging |
