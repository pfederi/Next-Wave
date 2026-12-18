# Next Wave API Documentation

The API lives in its own repository, [pfederi/next-wave-api](https://github.com/pfederi/next-wave-api), and runs at `https://api.nextwaveapp.ch` (Coolify). The old Vercel functions (`vesseldata-api.vercel.app/api/...`) were removed from this repo; paths below are now served without the `/api` prefix.

## Water Level API (MeteoNews)

### Endpoint
`GET /api/water-temperature` *(legacy endpoint name, now returns water levels only)*

### Description
Scrapes water level (Wasserpegel) data from meteonews.ch for Swiss lakes once per day and caches the results. 

**Note:** Water temperature is now provided by the separate Alplakes API (Eawag). This endpoint only returns water levels.

### Response Format
```json
{
  "lakes": [
    {
      "name": "Zürichsee",
      "temperature": 14,
      "waterLevel": "405.96 m.ü.M."
    },
    {
      "name": "Vierwaldstättersee",
      "temperature": 13,
      "waterLevel": "433.53 m.ü.M."
    }
  ],
  "lastUpdated": "2025-10-26T10:30:00.000Z",
  "debug": {
    "currentSwissTime": "26.10.2025, 12:30:00",
    "lakesCount": 32
  }
}
```

### Caching Strategy
- Data is cached for 24 hours (one day)
- Cache key includes the current date in Swiss timezone
- Automatic cache invalidation at midnight Swiss time
- If cache is unavailable or expired, fresh data is fetched from meteonews.ch

### Supported Lakes
The API tracks water temperatures for the following Swiss lakes:
- Zürichsee
- Vierwaldstättersee
- Genfersee
- Bodensee
- Thunersee
- Brienzersee
- Zugersee
- Walensee
- Bielersee
- Neuenburgersee
- Murtensee
- Lago Maggiore
- Luganersee
- Sempachersee
- Hallwilersee
- Greifensee
- Pfäffikersee
- Ägerisee
- Baldeggersee
- Sarnersee
- Alpnachersee
- Sihlsee
- Lauerzersee
- Türlersee
- Katzensee
- Lützelsee
- Silsersee
- Silvaplanersee
- St. Moritzersee
- Lac de Joux
- Burgäschisee
- Mettmenhaslisee

### Error Handling
If the API fails to fetch data, it returns:
```json
{
  "lakes": [],
  "lastUpdated": "2025-10-26T10:30:00.000Z",
  "error": "Error message"
}
```

### Usage in iOS App
The iOS app uses the `MeteoNewsAPI` class to fetch water levels and temperature fallback:

```swift
// Fetch all water levels and temperature data
let data = try await MeteoNewsAPI.shared.getWaterLevels()

// Get water level for a specific lake
let level = try await MeteoNewsAPI.shared.getWaterLevel(for: "Zürichsee")

// Preload data (called at app startup)
await MeteoNewsAPI.shared.preloadData()
```

### Data Source
Water level and fallback temperature data is sourced from [MeteoNews](https://meteonews.ch/de/Cms/D121/seen-in-der-schweiz).

**Temperature Strategy:**
- **Primary:** [Alplakes API (Eawag)](https://alplakes-api.eawag.ch/docs) provides water temperature + 2-day forecasts for 27 lakes
- **Fallback:** MeteoNews provides temperature for lakes not covered by Alplakes (no forecast available)
- This ensures maximum coverage while prioritizing high-quality forecast data

---

## Ship Deployment API

### Endpoint
`GET /api/ships`

### Description
Scrapes ship deployment data from ZSG (Zürichsee-Schifffahrtsgesellschaft) for the next 3 days.

### Response Format
```json
{
  "dailyDeployments": [
    {
      "date": "2025-10-26",
      "routes": [
        {
          "shipName": "Stadt Zürich",
          "courseNumber": "1"
        }
      ]
    }
  ],
  "lastUpdated": "2025-10-26T10:30:00.000Z",
  "debug": {
    "daysProcessed": 3,
    "firstDay": "2025-10-26",
    "lastDay": "2025-10-28",
    "currentSwissTime": "26.10.2025, 12:30:00"
  }
}
```

### Caching Strategy
- Data is cached for 24 hours (one day)
- Cache key includes the current date in Swiss timezone
- Automatic cache invalidation at midnight Swiss time

### Data Source
Ship deployment data is sourced from [ZSG Schiffeinsatz](https://einsatzderschiffe.zsg.ch/).


