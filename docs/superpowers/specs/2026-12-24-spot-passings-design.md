# Pass-bys at a spot (`nextwaveapp.ch/p`) — design

Date: 2026-12-24 · Status: draft for approval

## Intent

Foil Mates (pumpfoil dock app) links each of its spots to NextWave. Today the link
opens the nearest boat station (`nextwaveapp.ch/s/{uic}`). For pumpfoilers that is
only an approximation: a spot 1 km from a station never sees ships sailing the
other way from that station, and ships that don't stop at the station are missing
from its timetable even though they make the same waves.

Guy (Foil Mates) asked for a link to a **point** instead:

```
https://nextwaveapp.ch/p?lat=47.2966&lon=8.5650&name=Thalwil%20-%20Farb
```

NextWave shows the next **pass-bys at exactly that place**: time and direction,
including ships without a stop. Foil Mates only swaps the UIC for the spot's
coordinates. Patrick wants both steps (link + real pass-bys) built at once.

## Goals

- A universal link `/p?lat=&lon=&name=` that opens NextWave on a pass-by view for that point.
- Pass-bys computed from the existing ship-position model in `shipvisualization`
  (real GeoJSON routes, all ships of the lake, including those without a stop near the spot).
- A download page for `/p` when the app isn't installed (like `/s/{uic}`).

## Non-goals

- No saved spots, no reminders/notifications, no check-ins for pass-bys.
- No entry point other than the link (not from the Foil Mates docks sheet, not from the map).
- No Android support for `/p` in this round (the web page must not break Android users, see below).
- No change to the existing `/s/{uic}` links or the station view.
- Pass-by times are not shown on the web (same policy as `/s/`: times only in the app).

## Anti-goals

- Times that look precise but are often wrong: if no route passes close enough, show
  nothing rather than a guess along a straight line.
- A slow or broken screen when the server is unreachable: the view must degrade to
  "open nearest station".

## Constraints and context

- `shipvisualization` (Next.js 15, TypeScript, vitest; repo `pfederi/shipvisualization`,
  deployed at `https://shipvisualization.nextwaveapp.ch` via Coolify) already:
  - builds all legs of the day per lake from the stationboards of all its stations
    (`lib/positions.ts → buildDailySegments`), cached 6 h per lake and day
    (`lib/positions.server.ts → schedule()`), including connected lakes
    (`getConnectedLakes`);
  - attaches GeoJSON route coordinates per leg (`public/data/<lake>.geojson`,
    lake-specific matching for Zürichsee, Greifensee, Ägerisee);
  - computes a ship's position at a time with a speed profile (slow 250 m after
    departure and before arrival, cruising in between) in
    `lib/ship-position.ts → calculateShipPosition`;
  - exposes `GET /api/positions?lake=` (public, CORS `*`).
  - Station lists per lake live in `lib/stations/<lake>.ts` (name, lat, lon, uic_ref).
- `nextwavewapp` (Next.js, repo `pfederi/nextwavewapp`) serves
  `/.well-known/apple-app-site-association` (currently only `/s/*`) and the download
  page `src/app/s/[uic]/page.tsx` (OS detection, App Store / Play badges,
  "Open the app" via `nextwave://station?uic=` on iOS, Android intent).
- iOS app (`Next-Wave`): `handleDeepLink` in `Next Wave/NextWaveApp.swift` handles
  `https://nextwaveapp.ch/s/{uic}` and `nextwave://station?uic=|name=`. Associated
  domains `applinks:nextwaveapp.ch` and `www.nextwaveapp.ch` exist.
- Apple fetches AASA files through its CDN; a change to the AASA can take hours to a
  day to reach devices.
- Pushing to `main` of the web repos may trigger an automatic deploy (Coolify).
  Deploying is Patrick's call.

## Approaches (decided)

| | Approach | Trade-off |
|---|---|---|
| **A (chosen)** | New endpoint in `shipvisualization` reusing its daily legs, routes and position model | Real routes, ships without a stop included, one source of truth with the map, reusable by Android later. The app depends on a server so far used only for the map; the first request of a lake per day takes a few seconds (stationboards load). |
| B | Compute everything in the iOS app (bundle routes, load all stationboards, port the model to Swift) | No server, but the logic exists twice (TS + Swift, later Kotlin) and every user fires 20–40 transport.opendata.ch requests. |
| C | Endpoint in `next-wave-api` (api.nextwaveapp.ch) | All app APIs in one place, but the timetable/route logic and routes would be copied and maintained twice. |

Patrick chose **A**.

## Design

### 1. Endpoint `GET /api/passings` (shipvisualization)

```
GET https://shipvisualization.nextwaveapp.ch/api/passings?lat=47.2966&lon=8.5650
```

Public like `/api/positions` (no key, CORS `*`), `Cache-Control: public, s-maxage=60`.

**Lake selection:** the lake whose nearest station is closest to the point, using the
same runtime station data the map uses (`loadLakeData`, which also covers lakes whose
stations come from the GeoJSON, e.g. Walensee; `lib/stations/walensee.ts` is empty).
If that station is more than 5 km away → `404 { error: "no lake nearby" }`.
*(Builder's call, decided in review: the server's station lists differ from the app's
`stations.json` — ~36 server-only, ~30 app-only stations, Interlaken Ost has different
UICs — so the server does not return a "nearest station"; the app computes it, see §3.)*

**Algorithm (per leg of today's schedule for that lake, incl. connected lakes):**

1. Leg route = the leg's `routeCoordinates`, resolved with the lookup
   `calculateShipPosition` uses, **but only precise matches count**: the lake-specific
   lookups (Zürichsee, Greifensee, Ägerisee) and the primary match of
   `findRouteBetweenStations`. Its loose fallback (route points up to 5 km from the
   stations) and `findRouteNearStations` (a whole uncut route near one station) are not
   used for pass-bys, and neither is the straight-line fallback; such legs are skipped
   (anti-goal: no confident wrong times). The lookup reports its match quality to the
   caller; the map's behavior stays unchanged.
   *(Builder's call, decided in review.)* During implementation, log per lake how many
   legs of a day have a precise route and note the numbers in the PR, so weak lakes are
   visible.
2. Closest point of the route polyline to the spot (projection onto each polyline
   segment, distance in meters). If it is more than **`PASS_RADIUS_M = 600`** away the
   leg doesn't pass the spot.
3. Progress `p` = route length up to the closest point / total route length.
4. Time at the spot = invert the speed profile of `calculateShipPosition` for `p`
   (the inverse of the progress function: approach/cruise/approach phases), so pass-by
   times match where the map shows the ship. Extract the progress↔time math into one
   shared, tested function used by both.
5. Heading at that point = bearing of the polyline segment there.
6. If the closest point is within **150 m of the leg's `from` or `to` station**, the
   ship stops there. A stop yields **one entry per call**, not one per leg: the arriving
   leg and the departing leg of the same ship at that station are merged into one entry
   with `stopsAt = { station, arrival, departure }` and `time` = the arrival (the first
   wave at the spot). If only one of the two legs matches (first/last stop of a journey),
   the missing time is `null`. A leg that matches as a pass and the same ship's
   neighboring leg that matches as a stop at the same station are likewise merged into
   the stop entry. *(Builder's call, decided in review.)*

Keep pass-bys from **now − 2 min** (still worth knowing it just went by) onward, sorted
by time, at most **20**. If none are left today, return tomorrow's first ones (same rule
as `departuresFrom` in `positions.server.ts`).

**Response:**

```json
{
  "lake": "Zürichsee",
  "updatedAt": "2026-12-24T09:41:00.000Z",
  "passings": [
    {
      "time": "2026-12-24T10:12:00.000Z",
      "ship": "MS Panta Rhei",
      "course": "7",
      "from": "Thalwil (See)",
      "to": "Rüschlikon (See)",
      "destination": "Zürich Bürkliplatz (See)",
      "heading": 330,
      "distance_m": 180,
      "stopsAt": null
    },
    {
      "time": "2026-12-24T10:31:00.000Z",
      "ship": "MS Wädenswil",
      "course": "9",
      "from": "Oberrieden (See)",
      "to": "Thalwil (See)",
      "destination": "Rapperswil SG (See)",
      "heading": 140,
      "distance_m": 240,
      "stopsAt": { "station": "Thalwil (See)", "arrival": "2026-12-24T10:31:00.000Z", "departure": "2026-12-24T10:33:00.000Z" }
    }
  ]
}
```

`ship` is `"Schiff"` where the lake has no ship names (as today). `stopsAt` is set when
rule 6 applies, otherwise `null`.

**Errors:** `400` invalid/missing coordinates, `404` no lake within 5 km, `502`
timetable couldn't be loaded (same handling as `/api/positions`).

**Tests (vitest):** closest-point/projection math; inverse speed profile round-trips
with `calculateShipPosition` (position at the computed time is within a few meters of
the closest point); a leg whose route passes 1 km away is excluded; a non-stopping leg
past a station is included; stop detection; tomorrow fallback; lake selection and 404.

### 2. Web (nextwavewapp)

- Android: the Android app's App Links (branch `feature/station-app-links`) claim only
  `pathPrefix /s/`; `main` has no App Links. So `/p` always reaches this web page on
  Android. *(Checked in review.)*
- AASA: add `{ "/": "/p" }` to `components` and `"/p"` to `paths`.
- New page `src/app/p/page.tsx`: same layout as `/s/[uic]`, headline uses `name`
  ("Thalwil - Farb"), text "Upcoming boats passing this spot — in the free NextWave app."
  Validates `lat`/`lon` (numbers, Switzerland-ish bounds) else 404. "Open the app" on iOS →
  `nextwave://spot?lat=&lon=&name=`. On Android: store badge only, no "open the app"
  (the Android app doesn't handle `/p` yet). `robots: noindex`.

### 3. iOS app

- `handleDeepLink`: accept `https://(www.)nextwaveapp.ch/p?lat=&lon=&name=` and
  `nextwave://spot?lat=&lon=&name=`. Invalid coordinates → ignore (log).
- Presents a sheet **"Boats passing <name>"** over whatever is on screen
  (medium/large detents), English like the rest of the app:

```
Boats passing Thalwil - Farb              ✕
Zürichsee · nearest station Thalwil (See), 290 m

10:12        MS Panta Rhei     → Zürich Bürkliplatz
             180 m from the spot · passes
10:31–10:33  MS Wädenswil      → Rapperswil
             240 m from the spot · stops at Thalwil (See)
…
[ Open Thalwil (See) departures ]
Times are estimated from the timetable and ship routes.
```

  - Rows: time (HH:mm), ship name, direction "→ <destination>", distance from the
    spot, "passes" or "stops at <station>". Past rows (within the 2 min) dimmed.
  - Header and button use the **nearest station computed in the app** from its own
    `stations.json` (so the UIC is always one the app can open). The button opens that
    station's departures (existing selection by UIC) and closes the sheet.
    No nearest station within 5 km → no button.
  - Loading: spinner. Error/offline/404: message "Pass-bys aren't available right now"
    plus the same nearest-station button (local, so it works without the server).
  - Empty list: "No boats pass here for the rest of today."
- New `PassingsAPI` (URLSession, 25 s timeout because a cold first request
  of a lake takes up to ~17 s; no caching beyond the request; the server caches) and a `Passing` model decoding the response above.
- Unit tests: decoding, deeplink parsing for both URL forms, nearest-station fallback.

### 4. Foil Mates

When everything is deployed and the AASA change is live, tell Guy he can switch his
links from `/s/{uic}` to `/p?lat=&lon=&name=` (name URL-encoded). `/s/` keeps working.

## Release

- shipvisualization and nextwavewapp: own PRs; deploy when Patrick decides.
- iOS: next release after 4.2.0 (4.3.0). The `/p` link only does something useful once
  that release is out; until then, users without the update get the download page or,
  if the app is installed but old, the app opens without reacting. So Foil Mates
  switches only after 4.3.0 is live.

## Left to the builder

- Exact file/function names, how the speed-profile math is extracted and shared.
- Whether to prewarm a lake's schedule (e.g. on first request only, as today).
- Visual details of the sheet within the app's existing styles (colors, fonts as in
  `FoilMatesDocksSheet`).
- Tuning `PASS_RADIUS_M` and the stop radius after looking at real routes
  (document the final values).
