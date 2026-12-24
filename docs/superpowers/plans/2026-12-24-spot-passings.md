# Pass-bys at a spot (`nextwaveapp.ch/p`) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A link `https://nextwaveapp.ch/p?lat=&lon=&name=` opens NextWave on a sheet listing the next boats passing that exact point (time, ship, direction, passes/stops), computed by a new endpoint in `shipvisualization`.

**Architecture:** `shipvisualization` gets `GET /api/passings` that reuses its cached daily legs, GeoJSON routes and speed profile, and inverts the position model (closest route point → time). `nextwavewapp` adds `/p` to the AASA and a download page. The iOS app parses the link, calls the endpoint and shows a sheet; the nearest-station button is computed locally from `stations.json`.

**Tech Stack:** Next.js 15 + TypeScript + vitest (shipvisualization), Next.js (nextwavewapp, no test runner), SwiftUI + Swift Testing (iOS, `@testable import Next_Wave`).

**Spec:** `/Users/federi/Documents/Next-Wave/docs/superpowers/specs/2026-12-24-spot-passings-design.md`

**Repos and branches:**
- `~/Documents/GitHub/shipvisualization` → branch `feature/passings` (Tasks 1–4)
- `~/Documents/GitHub/nextwavewapp` → branch `feature/spot-links` (Task 5)
- `/Users/federi/Documents/Next-Wave` → branch `feature/spot-passings` (exists, has the spec; Tasks 6–8)

## Global Constraints

- Endpoint: `GET https://shipvisualization.nextwaveapp.ch/api/passings?lat=&lon=`, public, `Access-Control-Allow-Origin: *`, `Cache-Control: public, s-maxage=60`.
- `PASS_RADIUS_M = 600` (route within 600 m of the spot), stop radius `150` m from a leg's `from`/`to` station, window from `now − 2 min`, at most `20` entries, lake only if its nearest station is ≤ `5` km away.
- Only precise route matches (lake-specific lookups, `findRouteBetweenStations` "ideal"/"good"); never the 5 km fallback, `findRouteNearStations` or straight lines.
- The map's behavior (`/api/positions`, the web map) must not change.
- Errors: `400` invalid/missing coordinates, `404 {"error":"no lake nearby"}`, `502 {"error":"upstream failed"}`.
- App copy is English. iOS: `URLSession` timeout 10 s; nearest-station button only if a station of `stations.json` is ≤ 5 km away.
- Web pages show no times. Android: store badge only on `/p` (no "open the app").
- No deploys and no merges to `main` of the web repos without Patrick; each repo gets its own PR.
- Pushing changes to `RELEASE_NOTES.md` in Next-Wave publishes non-[Unreleased] sections to a public Gist: only add under `[Unreleased]`.

## Review Focus

1. A spot right at a station where several ships call: one row per call (arrival–departure merged), never duplicates → Task 3 test `mergesArrivalAndDepartureAtANearbyStation`.
2. Late evening / after midnight in Zurich: "today" and the tomorrow fallback use `zurichDate`, not UTC → Task 4 test `fallsBackToTomorrowAfterTheLastBoat` with `now = 2026-12-24T22:30:00Z` (23:30 Zurich).
3. A point on the Bielersee/Neuenburgersee/Murtensee system: schedule built from all connected lakes (`getConnectedLakes`) → Task 4 test `usesConnectedLakesForTheThreeLakes`.
4. Link without `name`, with `%20`, umlauts or a 300-char name: app shows "Boats passing this spot" when missing, trims name to 60 chars → Task 6 tests `spotLinkWithoutNameUsesFallbackTitle`, `spotLinkDecodesAndTrimsName`.
5. Cold app start from the link (lakes not loaded yet) and a slow first server request: load lakes before computing the nearest station; on timeout show the error state with the station button → Task 8 step "wire the sheet", verified manually in Task 8 Step 6.

---

### Task 1: Shared speed profile (shipvisualization)

**Files:**
- Create: `lib/speed-profile.ts`
- Modify: `lib/ship-position.ts` (`calculateShipPosition`, progress math in lines ~318–355)
- Test: `lib/speed-profile.test.ts`

**Interfaces:**
- Produces: `progressAtElapsed(elapsedMin: number, totalMin: number, distanceKm: number): number` and `elapsedAtProgress(progress: number, totalMin: number, distanceKm: number): number` (both clamp to [0,1] / [0,totalMin]); `APPROACH_DISTANCE_KM = 0.25`.

- [ ] **Step 1: Branch** `git checkout -b feature/passings` in `~/Documents/GitHub/shipvisualization`, `npm ci`.
- [ ] **Step 2: Write failing tests** in `lib/speed-profile.test.ts`:
  - `roundTrips`: for `distanceKm ∈ {0.4, 1.2, 5}`, `totalMin = 12`, `p ∈ {0, 0.05, 0.2, 0.5, 0.9, 0.98, 1}`: `progressAtElapsed(elapsedAtProgress(p,12,d),12,d)` ≈ `p` (±1e-9).
  - `matchesOldProfile`: `progressAtElapsed(3, 12, 5)` equals the value the current inline code yields for the same inputs (compute once from the current code and pin it).
  - `shortLegIsLinear`: `distanceKm = 0.4` (≤ 2·0.25) → `elapsedAtProgress(0.5, 10, 0.4) === 5`.
- [ ] **Step 3: Run** `npx vitest run lib/speed-profile.test.ts` → FAIL (module missing).
- [ ] **Step 4: Implement** `lib/speed-profile.ts` by moving the existing phase math (approach at half speed, quadratic accel/decel) out of `calculateShipPosition`; `elapsedAtProgress` is its inverse:

```
D = distanceKm, dA = 0.25, eq = (D − 2dA) + 4dA, tA = 2dA/eq·T, tC = (D − 2dA)/eq·T
D ≤ 2dA:              t = p·T
p < dA/D:             t = tA·sqrt(p·D/dA)
p < (D − dA)/D:       t = tA + (p − dA/D)/((D − 2dA)/D)·tC
else:                 n = 1 − sqrt(1 − (p − (D − dA)/D)·D/dA);  t = tA + tC + n·tA
```
  Then make `calculateShipPosition` call `progressAtElapsed`.
- [ ] **Step 5: Run** `npm test` → all tests PASS (existing `positions*.test.ts` unchanged).
- [ ] **Step 6: Commit** `git commit -am "refactor: extract the ship speed profile and its inverse"` (add the new files).

### Task 2: Route match quality (shipvisualization)

**Files:**
- Modify: `lib/ship-position.ts` (`RouteSegment`, `findRouteBetweenStations`, `createRouteSegmentFromStationboard`)
- Test: `lib/route-match.test.ts`

**Interfaces:**
- Produces: `RouteSegment.routeMatch?: 'precise' | 'fallback'`; exported `findRouteBetweenStationsWithMatch(routes, from, to, courseNumber?, lakeId?): { coordinates: RouteCoordinate[]; match: 'ideal' | 'good' | 'fallback' } | null`. `findRouteBetweenStations` stays (wraps it) so the map is unchanged.

- [ ] **Step 1: Write failing tests** in `lib/route-match.test.ts` using a synthetic `ShipRouteData` straight north–south line:
  - `stationsOnTheRouteArePrecise`: stations 100 m from the line → `createRouteSegmentFromStationboard(...)!.routeMatch === 'precise'`.
  - `stationsFarFromTheRouteAreFallback`: stations 3 km from the line → `routeMatch === 'fallback'`.
  - `noRouteLeavesMatchUndefined`: empty routes → `routeMatch` undefined.
- [ ] **Step 2: Run** `npx vitest run lib/route-match.test.ts` → FAIL.
- [ ] **Step 3: Implement**: move the body of `findRouteBetweenStations` into `findRouteBetweenStationsWithMatch` returning `bestMatchType`; in `createRouteSegmentFromStationboard` set `routeMatch = 'precise'` for Greifensee/Ägerisee lake-specific hits and for `ideal`/`good`, `'fallback'` for `fallback`.
- [ ] **Step 4: Run** `npm test` → PASS.
- [ ] **Step 5: Commit** `git commit -am "feat: record how precisely a leg's route was matched"`.

### Task 3: Pass-by computation, pure (shipvisualization)

**Files:**
- Create: `lib/passings.ts`
- Test: `lib/passings.test.ts`

**Interfaces:**
- Consumes: `ScheduleSegment` (`lib/positions.ts`), `elapsedAtProgress` (Task 1), `routeMatch` (Task 2).
- Produces:
```ts
export const PASS_RADIUS_M = 600, STOP_RADIUS_M = 150, LOOKBACK_MS = 120_000, MAX_PASSINGS = 20
export interface ApiPassing {
  time: string; ship: string; course: string; from: string; to: string; destination: string
  heading: number; distance_m: number
  stopsAt: { station: string; arrival: string | null; departure: string | null } | null
}
export function closestPointOnRoute(route: RouteCoordinate[], point: { lat: number; lon: number }):
  { distanceM: number; alongKm: number; totalKm: number; heading: number }
export function computePassings(segments: { segment: ScheduleSegment }[], point: { lat: number; lon: number }, now: Date): ApiPassing[]
```
  `course` = short course number as in `toApiShips` (`shortCourse`); `ship` = `resolvedShipName`; times ISO.

- [ ] **Step 1: Write failing tests** in `lib/passings.test.ts` (synthetic segments with `routeMatch: 'precise'` and straight routes near Thalwil; build segments with a small helper like in `positions.server.test.ts`):
  - `closestPointProjectsOntoTheSegment`: route (47.30,8.56)→(47.28,8.58), point 200 m off the middle → `distanceM` ≈ 200 (±10), `alongKm/totalKm` ≈ 0.5 (±0.02), `heading` ≈ 150 (±5).
  - `passWithinRadiusGetsInterpolatedTime`: leg 10:00→10:12, point at mid-route 180 m off → one entry, `time` = `departure + elapsedAtProgress(p,12,D)` (±1 s), `stopsAt === null`, `distance_m === 180` (±10).
  - `legFarAwayIsExcluded`: route 1 km from the point → `[]`.
  - `nonStoppingLegPastAStationIsIncluded`: leg Horgen→Rüschlikon passing the spot near Thalwil → included with `from: 'Horgen (See)'`.
  - `fallbackRoutesAreSkipped`: same leg with `routeMatch: 'fallback'` → `[]`.
  - `mergesArrivalAndDepartureAtANearbyStation`: ship arrives Thalwil 10:31 (leg Oberrieden→Thalwil) and leaves 10:33 (Thalwil→Rüschlikon), point 100 m from Thalwil → exactly one entry, `time` 10:31, `stopsAt = { station: 'Thalwil (See)', arrival: 10:31, departure: 10:33 }`.
  - `firstStopHasNoArrival`: journey starts at Thalwil → `stopsAt.arrival === null`.
  - `windowAndLimit`: entries before `now − 2 min` dropped; 25 matching legs → 20 entries, sorted by `time`.
- [ ] **Step 2: Run** `npx vitest run lib/passings.test.ts` → FAIL.
- [ ] **Step 3: Implement** `closestPointOnRoute` (local equirectangular projection per polyline segment is accurate enough at these distances) and `computePassings`: per precise leg → closest point → skip if > 600 m → if within 150 m of `from`/`to` coordinates it's a stop at that station, else a pass at `departureTime + elapsedAtProgress(...)`; then merge stops of the same ship (`resolvedShipName` + `internalCourseNumber`) at the same station into one entry (arrival from the leg ending there, departure from the leg starting there, `time` = arrival ?? departure); drop `time < now − 2 min`; sort; take 20.
- [ ] **Step 4: Run** `npm test` → PASS.
- [ ] **Step 5: Commit** `git commit -am "feat: compute boat pass-bys at a point from the daily legs"` (add new files).

### Task 4: Endpoint `/api/passings` (shipvisualization)

**Files:**
- Modify: `lib/positions.server.ts` (export the cached schedule)
- Create: `lib/passings.server.ts`, `app/api/passings/route.ts`
- Test: `lib/passings.server.test.ts`, `app/api/passings/route.test.ts`

**Interfaces:**
- Consumes: `computePassings` (Task 3), `zurichDate`, `getConnectedLakes`, `loadLakeData`, `LAKES`.
- Produces: `export function getLakeSchedule(lakeId: string, date: string): Promise<{ segments: { segment: ScheduleSegment }[] }>` (the existing private `schedule()`); `findLakeForPoint(lat: number, lon: number): Promise<{ lakeId: string; distanceM: number } | null>`; `getPassings(lat: number, lon: number, now?: Date): Promise<{ lake: string; updatedAt: string; passings: ApiPassing[] } | null>` (null = no lake within 5 km; `lake` = display name `LAKES[id].name`).

- [ ] **Step 1: Write failing tests**:
  - `lib/passings.server.test.ts` (mock `getLakeSchedule` and station data via `vi.mock`):
    - `picksTheLakeOfTheNearestStation`: point 300 m from Thalwil → `zurichsee`; point in Bern → `null`.
    - `usesConnectedLakesForTheThreeLakes`: point near Biel → schedule requested for `bielersee` (whose `loadSchedule` already merges connected lakes); assert the lake id passed.
    - `fallsBackToTomorrowAfterTheLastBoat`: `now = 2026-12-24T22:30:00Z`, today's legs all earlier → passings from `getLakeSchedule(lake, '2026-12-25')`.
  - `app/api/passings/route.test.ts` (mock `@/lib/passings.server` like `app/api/positions/route.test.ts`): `200` with CORS and `Cache-Control: public, s-maxage=60`; `400` for missing `lat`, `lat=abc`, `lat=95`; `404 {"error":"no lake nearby"}` when `getPassings` returns null; `502 {"error":"upstream failed"}` when it throws.
- [ ] **Step 2: Run** `npx vitest run lib/passings.server.test.ts app/api/passings` → FAIL.
- [ ] **Step 3: Implement**: export `getLakeSchedule` from `positions.server.ts` (rename of `schedule`, keep its callers); `findLakeForPoint` iterates `Object.keys(LAKES)` with `loadLakeData` (memoize per lake; confirm it returns Walensee's GeoJSON stations on the server, else load them via `loadRoutesFromFile`-style file read) and uses the haversine distance; `getPassings` computes today via `zurichDate(now)`, falls back to tomorrow when `computePassings` is empty; log once per loaded schedule `passings: <lake> <precise>/<total> legs with a precise route`. Route handler mirrors `app/api/positions/route.ts` (CORS, OPTIONS, error mapping).
- [ ] **Step 4: Run** `npm test && npm run build` → PASS, build succeeds.
- [ ] **Step 5: Smoke test** `npm run dev`, then `curl "http://localhost:3000/api/passings?lat=47.2933&lon=8.5712"` → JSON with `lake: "Zürichsee"` and passings near Thalwil; note the logged precise/total counts for Zürichsee and 2–3 other lakes (call with a point on each) for the PR.
- [ ] **Step 6: Commit and PR** `git commit -am "feat: GET /api/passings, next boats passing a point"`, `git push -u origin feature/passings`, `gh pr create` with the response format, the coverage numbers and "deploy after merge (Coolify)". Do not merge.

### Task 5: `/p` in AASA and download page (nextwavewapp)

**Files:**
- Modify: `src/app/.well-known/apple-app-site-association/route.ts`
- Create: `src/app/p/page.tsx`

**Interfaces:** none consumed; produces the URL contract `https://nextwaveapp.ch/p?lat=&lon=&name=` and iOS fallback `nextwave://spot?lat=&lon=&name=`.

- [ ] **Step 1: Branch** `git checkout -b feature/spot-links`, `npm ci`.
- [ ] **Step 2: AASA**: `components: [{ '/': '/s/*' }, { '/': '/p' }]`, `paths: ['/s/*', '/p']`.
- [ ] **Step 3: Page** `src/app/p/page.tsx`, copied structure of `src/app/s/[uic]/page.tsx`: reads `searchParams.lat/lon/name`; `notFound()` unless lat ∈ [45.5, 48], lon ∈ [5.5, 10.8]; headline = name (trimmed to 60 chars) or "This spot"; text "Upcoming boats passing this spot — in the free NextWave app."; iOS "Open the app" → `nextwave://spot?lat=…&lon=…&name=…` (encoded); Android: Play badge only, no open link; `robots: { index: false }`.
- [ ] **Step 4: Verify** `npm run build` succeeds; `npm run dev`, then `curl -s localhost:3000/.well-known/apple-app-site-association` contains `"/p"`; `curl -s -A iPhone "localhost:3000/p?lat=47.2933&lon=8.5712&name=Thalwil%20-%20Farb"` contains `Thalwil - Farb` and `nextwave://spot?lat=47.2933`; `curl -s -o /dev/null -w "%{http_code}" "localhost:3000/p?lat=abc&lon=1"` → `404`.
- [ ] **Step 5: Commit and PR** `git commit -am "feat: /p spot links (AASA + download page)"`, push, `gh pr create`. Do not merge.

### Task 6: Deep link parsing (iOS)

**Files:**
- Create: `Next Wave/Models/DeepLink.swift`
- Modify: `Next Wave/NextWaveApp.swift` (`handleDeepLink` uses `DeepLink.parse`)
- Test: `Next WaveTests/DeepLinkTests.swift`

**Interfaces:**
- Produces:
```swift
struct SpotLink: Identifiable, Equatable { let latitude: Double; let longitude: Double; let name: String?; var id: String; var title: String }  // title: "Boats passing \(name)" or "Boats passing this spot"
enum DeepLink: Equatable {
    case station(uic: String?, name: String?, date: Date?)
    case spot(SpotLink)
    static func parse(_ url: URL) -> DeepLink?
}
```
  `name` is trimmed of whitespace, empty → nil, max 60 characters.

- [ ] **Step 1: Write failing tests** (`DeepLinkTests`, Swift Testing):
  - `stationUniversalLink`: `https://nextwaveapp.ch/s/8503674` → `.station(uic: "8503674", name: nil, date: nil)`; `www.` host too.
  - `stationCustomScheme`: `nextwave://station?uic=8503674&date=2026-12-24` → uic + date; `?name=Thalwil%20(See)` → name.
  - `spotUniversalLink`: `https://nextwaveapp.ch/p?lat=47.2966&lon=8.5650&name=Thalwil%20-%20Farb` → `.spot` with 47.2966, 8.5650, name "Thalwil - Farb", title "Boats passing Thalwil - Farb".
  - `spotCustomScheme`: `nextwave://spot?lat=47.2966&lon=8.565` → `.spot`.
  - `spotLinkWithoutNameUsesFallbackTitle`: no `name` → title "Boats passing this spot".
  - `spotLinkDecodesAndTrimsName`: `name=%20Z%C3%BCrichhorn%20` → "Zürichhorn"; a 300-char name → 60 chars.
  - `invalidLinksAreIgnored`: `/p?lat=abc&lon=8`, `/p?lat=95&lon=8`, `/x/1`, `https://example.com/s/1` → nil.
- [ ] **Step 2: Build tests** `xcodebuild build-for-testing -scheme NextWave -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO` → FAIL (types missing). (No simulator runtime on this machine: tests compile here; Patrick runs them in Xcode.)
- [ ] **Step 3: Implement** `DeepLink.parse` (move the URL parsing out of `handleDeepLink`; valid lat −90…90, lon −180…180) and make `handleDeepLink` switch on it (`.station` keeps today's behavior; `.spot` is handled in Task 8, until then log).
- [ ] **Step 4: Build** same command → `TEST BUILD SUCCEEDED`.
- [ ] **Step 5: Commit** `git commit -m "refactor(deeplink): parse links in DeepLink, add /p spot links"`.

### Task 7: Passings API and nearest station (iOS)

**Files:**
- Create: `Next Wave/Models/Passing.swift`, `Next Wave/API/PassingsAPI.swift`
- Modify: `Next Wave/Services/GeoMath.swift` (nearest station helper) or create `Next Wave/Services/NearestStation.swift`
- Test: `Next WaveTests/PassingTests.swift`

**Interfaces:**
- Produces:
```swift
struct Passing: Decodable, Identifiable, Equatable {
    let time: Date; let ship: String; let course: String; let from: String; let to: String
    let destination: String; let heading: Double; let distanceM: Double; let stopsAt: Stop?
    struct Stop: Decodable, Equatable { let station: String; let arrival: Date?; let departure: Date? }
    var id: String  // "\(ship)|\(course)|\(time)"
}
struct PassingsResponse: Decodable { let lake: String; let updatedAt: Date; let passings: [Passing] }
enum PassingsError: Error { case noLakeNearby, badStatus(Int) }
actor PassingsAPI { static let shared; init(session: URLSession = .shared); func passings(latitude: Double, longitude: Double) async throws -> PassingsResponse; static func request(latitude: Double, longitude: Double) -> URLRequest }
enum NearestStation { static func find(latitude: Double, longitude: Double, in lakes: [Lake], maxDistance: Double = 5_000) -> (station: Lake.Station, lake: Lake, distance: Double)? }
```
  JSON keys snake_case (`distance_m`, `stopsAt` stays camel as in the spec); dates ISO 8601 with fractional seconds. `404` → `PassingsError.noLakeNearby`.

- [ ] **Step 1: Write failing tests**: `decodesTheSpecExample` (both entries of the spec's response, incl. `stopsAt` with arrival/departure); `stopWithoutArrivalDecodes` (`"arrival": null`); `requestHasQueryAndTimeout` (host `shipvisualization.nextwaveapp.ch`, path `/api/passings`, `lat=47.296600`, `lon=8.565000`, `timeoutInterval == 10`); `nearestStationWithin5km` (point near Thalwil with the app's `stations.json` → "Thalwil (See)", distance < 400) and `nearestStationNilFarAway` (Bern → nil).
- [ ] **Step 2: Build tests** → FAIL.
- [ ] **Step 3: Implement** per the interfaces (load `stations.json` in tests the way existing tests load bundle data, or build `Lake` values via JSON decoding).
- [ ] **Step 4: Build tests** → `TEST BUILD SUCCEEDED`.
- [ ] **Step 5: Commit** `git commit -m "feat: passings API client and nearest station lookup"`.

### Task 8: Pass-by sheet and wiring (iOS)

**Files:**
- Create: `Next Wave/Views/SpotPassingsSheet.swift`
- Modify: `Next Wave/NextWaveApp.swift` (`@State var spotLink: SpotLink?`, `.sheet(item:)`, `.spot` case), `RELEASE_NOTES.md` (`[Unreleased]` only)

**Interfaces:**
- Consumes: `SpotLink` (Task 6), `PassingsAPI`, `Passing`, `NearestStation` (Task 7), `LakeStationsViewModel.selectStation(_:)`, `loadLakes()`.

- [ ] **Step 1: Sheet** `SpotPassingsSheet(spot: SpotLink, lakes: [Lake], onOpenStation: (Lake.Station) -> Void)`: states loading / loaded / empty / error, exactly the copy and layout of the spec §3 (title, "<lake> · nearest station <name>, <m> m", rows "HH:mm" or "HH:mm–HH:mm", ship, "→ <destination>", "<m> m from the spot · passes" / "· stops at <station>", past rows dimmed, button "Open <station> departures", footer "Times are estimated from the timetable and ship routes.", empty "No boats pass here for the rest of today.", error "Pass-bys aren't available right now"). Header lake name: from the response, else the nearest station's lake. Styles like `FoilMatesDocksSheet` (`Color("background-color")`, `text-color`, close button), detents `[.medium, .large]`. Distances via `FoilDock.formatDistance`.
- [ ] **Step 2: Wire the sheet** in `NextWaveApp`: `.spot(link)` → `Task { @MainActor in if lakes.isEmpty { await loadLakes() }; spotLink = link }`; `.sheet(item: $spotLink)`; `onOpenStation` → `lakeStationsViewModel.selectedDate = Date(); selectStation(station); spotLink = nil`.
- [ ] **Step 3: Release notes**: under `## [Unreleased]` add "### New — **Boats passing a spot**: links like `nextwaveapp.ch/p?lat=…&lon=…` (e.g. from Foil Mates) show the next boats passing that exact place, with time, direction and whether they stop, including boats without a stop nearby".
- [ ] **Step 4: Build** `xcodebuild build-for-testing ...` → `TEST BUILD SUCCEEDED`, no new warnings in the new files.
- [ ] **Step 5: Commit and push** `git commit -m "feat: sheet with the boats passing a spot (nextwaveapp.ch/p)"`, `git push -u origin feature/spot-passings`, `gh pr create` (body: depends on the shipvisualization PR being deployed and the nextwavewapp AASA change; manual test steps below). Do not merge.
- [ ] **Step 6: Manual test (Patrick, on a device)**: with the endpoint deployed, open `nextwave://spot?lat=47.2933&lon=8.5712&name=Thalwil%20-%20Farb` from Notes (app killed first and app running) → sheet with Thalwil pass-bys; button opens Thalwil departures; airplane mode → error state with the button; `nextwave://spot?lat=46.95&lon=7.45` (Bern) → "Pass-bys aren't available right now", no button.
