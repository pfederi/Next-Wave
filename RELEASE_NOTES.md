# NextWave App - Release History

## [Unreleased]

<!-- Already in 4.3.0, announce once Foil Mates links its spots with /p -->
### New
- **Boats passing a spot**: links like `nextwaveapp.ch/p?lat=…&lon=…` (e.g. from Foil Mates) show the next boats passing that exact place, with time, direction and whether they stop, including boats without a stop nearby
  - Sheet "Boats passing <spot>" with the next pass-bys; past boats are dimmed, tomorrow's are marked "Tomorrow"
  - Button to open the departures of the nearest boat station (within 5 km)
  - Also opens over another open sheet, swaps to a new spot when a second link arrives, and offers "Try again" when the pass-bys can't be loaded

## Version 4.3.0 (December 27, 2026)

### Improvements
- **Weather**: now loads through the NextWave server, which caches the forecast per station
- **Sun times**: twilight phases are calculated on the device, so they also work offline
- **Foil Mates docks**: now load through the NextWave server, which caches the docks per station

## Version 4.2.0 (December 24, 2026)

### New
- **Foil Mates docks nearby**: The station view shows pumpfoil docks from the Foil Mates community near the boat station (live from the Foil Mates partner API, within 1 km)
  - Compact row below the station with the number of docks and the closest distance
  - Sheet with each dock's distance, start types and infrastructure; tapping a dock opens it in Foil Mates (or its web page if the app isn't installed)
  - If Foil Mates data is unavailable, a Foil Mates banner in the same place opens the Foil Mates app (or the App Store if it isn't installed)
  - Can be turned off in Settings › Display Options ("Show Foil Mates Docks")
- **Open stations from partner links**: Links like `nextwaveapp.ch/s/{uic}` (e.g. from Foil Mates) open the station's departures directly in the app

### Fixed
- **Departures not loading**: Departures load again after the timetable service changed one of its data formats
- **Station data**: Corrected the UIC numbers of Herrliberg, Lindau, Interlaken Ost and Engelberg-Wingreis

## Version 4.1.0 (August 31, 2026)

### New
- **Water level history**: See the last 40 days of water level for your lake, right above Best Surf Sessions
  - Line chart of the daily level over the last 40 days, with a marked long-term median
  - Current level, median, and day-over-day change shown as quick stats

### Improvements
- **Info banners**: App banners can now show as "Info" as well as "Promo", so important notices are visually distinct from promotions

## Version 4.0.1 (June 25, 2026)

### New
- **Greifensee**: Added the boats on Greifensee — 5 stations (Maur, Fällanden, Greifensee, Uster, Mönchaltorf), now selectable in the list and on the map

### Improvements
- **More accurate ride distance**: Verified rides now measure distance from speed over time instead of summing GPS points, which removes the ~10% overshoot from GPS scatter (now matches Foilmotion closely)
- **Verified rides count everywhere**: A verified Foilmotion session now counts as a wave on the leaderboard (overall and at its station), in "My Stations", and toward the station/lake badges
- **Verified station badges**: New verified badges for riding at 3, 5, and 10 different stations
- **Leaderboard**: Riders without a display name now appear as "Anonymous", so ranks always match the list (no more skipped places)

### Fixed
- **Leaderboard ranking**: Fixed your rank showing a gap (e.g. #3 with only two riders visible) when an unnamed rider sat in between

## Version 4.0.0 (June 19, 2026)

### New
- **Badges & Achievements**: Collect badges as you ride
  - Earn badges for milestones, stations and lakes explored, streaks, seasons, time of day, and special moments
  - New "My Badges" screen shows earned badges up top and locked ones with their progress below
  - See how your total waves rank on the leaderboard, overall and per station
- **Verified Rides with Foilmotion**: Import a Foilmotion GPX session and earn verified badges
  - Next Wave matches your track against the Swiss boat timetable and credits the waves you rode behind a Kursschiff
  - Verified badges for longest ride, top speed, total distance, and number of sessions
  - Verified and regular badges share the same Earned/Locked grids, marked with the Foilmotion logo
  - Import summary shows how many wake-thieving rides were detected

## Version 3.8.0 (June 16, 2026)

### New
- **Wave Check-in**: See who's riding each wave and let others know you're coming
  - Tap the check-in badge on any upcoming wave to join — or leave again
  - The badge shows how many foilers plan to ride that departure
  - Open it to see who's going by name, plus anyone joining anonymously
  - Set your display name once (or stay anonymous) in Settings; change it any time
  - Updates live across devices, so the lineup stays current
  - Fully optional and can be turned off in Settings

### Fixed
- **Date Switching**: Switching from today to the next day no longer showed the previous day's departures

## Version 3.7.1 (June 10, 2026)

### Improvements
- **Add to Calendar**: New "Add to Calendar" option in the wave share sheet
  - Save a wave departure directly to your calendar as an event
  - Event notes include water level info and "Created with Next Wave"
  - Plan your sessions without leaving the app

### Fixed
- **Complete Departures List**: Departures are no longer cut off after 30 entries
  - The list now shows all departures of the day, not just the first 30
  - Fixes a bug where later departures were missing

## Version 3.7.0 (March 28, 2026)

### Improvements
- **Ship Display**: Ship name chip is no longer shown when no data is available
  - No more "No data" chip for unknown ships
  - Cleaner UI without empty placeholders
- **New Ship Fetching**: Revised scraping concept for ship data
- **Server Update**: Ships API migrated to new Coolify server
- **Fetch Optimization**: Improved fetch times for ship data

## Version 3.6.4 (March 4, 2026)

### Fixed
- **Weather Data in Production**: Fixed critical issue where weather data wasn't displayed in production builds
  - Simplified API key configuration to use Config.swift directly
  - Weather information now works reliably in both development and production
  - Ensures consistent weather data display across all build configurations

## Version 3.6.2 (January 21, 2026)

### Improvements
- **Better Icon Spacing**: Improved toolbar icon alignment
  - Icons in the navigation bar now have consistent spacing
  - Better visual balance on both home and station views
  - More comfortable tap targets for all toolbar buttons

- **Share Feature Enhancements**: Improved sharing experience
  - Water level information now included when sharing waves via WhatsApp, Messages, or Mail
  - Previously only available for today's departures, now included for all future departures
  - Platform-optimized links: Full link in Mail, compact link in WhatsApp/Messages
  - No more large preview cards in Messages/WhatsApp for cleaner sharing
  - Helps friends see complete wave conditions when planning sessions together

### Fixed
- **Consistent UI**: Toolbar icons now have uniform padding across all screens
- **Link Previews**: Removed unwanted App Store preview cards in shared messages

## Version 3.6.1 (January 19, 2026)

### Improvements
- **Better Scrolling**: Fixed scrolling issue with announcement tiles
  - You can now scroll up and down freely on the home screen
  - Swipe left still works to dismiss announcements
  - Improved gesture detection for smoother interaction

- **Supporters Page**: New link to view our amazing supporters
  - Find it in Settings under Links
  - Thank you to everyone who helps keep this app running!

## Version 3.6.0 (January 8, 2026)

### What's New
- **Announcements & Updates**: Stay informed with in-app notifications
  - Important announcements appear on your home screen
  - Swipe left to dismiss notifications you've seen
  - Optional: Tap links to learn more in Safari
  - Turn off in Settings if you prefer not to see them
  - Reset dismissed messages anytime in Settings

- **Modern Date Navigation**: Easier way to browse upcoming days
  - Swipe left or right to quickly switch between days
  - Today's date is highlighted with a blue border
  - Smooth animations and haptic feedback
  - See the next 7 days at a glance

- **Clear All Cache**: Fresh start when you need it
  - New option in Settings to clear all cached data
  - Helpful if the app shows outdated information
  - Forces the app to reload everything fresh

### Improvements
- **Faster App Experience**: Departures now appear instantly
  - No more waiting for weather data to load
  - Ship names and weather load smoothly in the background
  - Everything updates automatically when ready

- **Better Loading Indicators**: Know what's happening
  - "Loading..." shown while ship names are being fetched
  - "No data" only appears when information is truly unavailable
  - Clear distinction between loading and missing data

- **More Reliable**: Fixed several crashes and bugs
  - App is more stable and responsive
  - Better memory management
  - Improved performance on all devices

## Version 3.5.1 (November 24, 2025)

### Improvements
- **Much Faster Loading**: Water temperature data loads 10-15x faster
  - App starts in 1-2 seconds instead of 15-30 seconds
  - All Swiss lakes load at the same time
  
- **Smoother Station Switching**: No more flickering when changing stations
  - Instant loading state
  - Smoother transitions between stations
  - Better handling of cached data

---

## Version 3.5.0 (November 19, 2025)

### What's New
- **More Accurate Water Temperatures**: Scientific data from Eawag research institute
  - Precise temperatures with one decimal place (e.g. 18.5°C)
  - Temperature forecasts for the next 2 days
  - Shows temperature at your exact departure time
  - Covers 15+ Swiss lakes including Zurich, Lucerne, Constance, Geneva, and more
  - Updates automatically every 3 hours

---

## Version 3.4.4 (November 2025)

### What's New
- **Albis-Class Filter**: Find the best waves on Lake Zurich
  - Flip your device 180° in departure view to see only the best ships
  - Shows MS Albis, EMS Uetliberg, and EMS Pfannenstiel
  - Turn on/off in Settings
  - Enabled by default

### Improvements
- **Better Ship Information**: Clearer when ship data is unavailable
- **More Reliable Data**: Improved loading of ship assignments

---

## Version 3.4.3 (November 2025)

### Improvements
- **Wetsuit Recommendations**: Updated winter wetsuit thickness for better clarity

---

## Version 3.4.2 (November 2025)

### What's New
- **Daylight Indicators**: See at a glance when departures occur
  - Sun icon for daytime departures
  - Twilight icon for dawn and dusk
  - Moon icon for nighttime departures
  - Plan your sessions around daylight hours

---

## Version 3.4.1 (November 2025)

### Improvements
- **Better Water Level Icons**: Arrows show if water is high or low
  - Arrow up (↑) when water level is above average
  - Arrow down (↓) when water level is below average
  - Instantly see conditions without reading numbers

---

## Version 3.4 (November 2025)

### What's New
- **Smart Wetsuit Recommendations**: Know what to wear before you go
  - Get personalized wetsuit thickness suggestions
  - Based on water temperature and wind chill
  - From 0.5-2mm shorties to 6/5mm winter wetsuits
  - Uses the 30°C rule for optimal comfort

- **Weather Help**: Tap to learn what everything means
  - Tap any weather line to see detailed explanations
  - Understand all weather icons and values
  - Learn about different weather conditions
  - Always available when you need it

- **Share Your Sessions**: Invite friends to join you
  - Share wave details via WhatsApp, Messages, or Mail
  - Includes all important info: time, ship, weather, and more
  - Fun intro messages for each share
  - One-tap sharing

### Improvements
- **Better Weather Layout**: Easier to read at a glance
  - Full-width weather display
  - Clear icons for each data point
  - Better spacing and organization

---

## Version 3.3.1 (October 2025)

### Bug Fixes
- Fixed ship names not loading for all 3 days
- Improved scrolling in departures list
- Better handling when changing dates

---

## Version 3.3 (October 2025)

### What's New
- **Water Level Information**: Know the current water conditions
  - See current water level for all major Swiss lakes
  - Shows difference from average (e.g., "+7 cm" or "-5 cm")
  - Helpful for foilers to assess depth
  - Updates automatically once per day

### Improvements
- **Faster Ship Information**: Ship names appear instantly
  - No more "Loading..." indicators
  - Smart caching for better performance
  - Shows ship assignments for the next 3 days
- **Smoother Experience**: Less flickering and better loading

---

## Version 3.0 (September 2025)

### What's New
- **Water Temperature**: See how cold (or warm!) the water is
  - Real-time temperatures for 30+ Swiss lakes
  - Updates automatically every day
  - Displayed alongside weather information

- **Best Session Finder**: Find the best times to go out
  - Prioritizes ships that make the biggest waves
  - Focuses on daylight hours
  - Shows you 1-2 hour session windows
  - Smart scoring based on wave quality and frequency

---

## Version 3.2 (September 2025)

### Improvements
- **Better Widgets**: Smarter widgets with multi-day support
  - Automatic updates when you open the app
  - Better sync between app, widgets, and watch
  - Improved settings

---

## Version 3.1 (September 2025)

### Improvements
- **Security Updates**: Latest security fixes
- **Better Reliability**: Improved error handling throughout the app

---

## Version 2.9.1 (August 2025)

### Improvements
- **Better Watch App**: More accurate nearest station detection
  - Improved location updates
  - Better station availability display
  - More responsive

---

## Version 2.9 (August 2025)

### What's New
- **Apple Watch App**: NextWave on your wrist!
  - Full-featured watch app with complications
  - Use favorite stations or nearest station automatically
  - Works on all watch faces
  - Home screen and lock screen widgets
  - Syncs with your iPhone in real-time

---

## Version 2.8.5 (July 2025)

### Improvements
- **Better Time Display**: Fixed time zone handling
  - Correct sunrise and sunset times
  - Proper daylight saving time support
  - All times in Swiss time zone
- **More Stations**: Added additional ferry stations

---

## Version 2.8.4 (July 2025)

### Improvements
- **Better Date Handling**: More reliable date and time operations

---

## Version 2.8 (July 2025)

### What's New
- **New Name**: "NextWave" (one word) - fresh look, same great app!
- **Weather in Favorites**: See weather info on your favorite station tiles

---

## Version 2.7.1 (June 2025)

### Improvements
- **Better Date Behavior**: More consistent when selecting stations
- **More Fun Messages**: Added variety to "no waves" messages
- **Easier Reordering**: Improved drag & drop for favorites

---

## Version 2.7 (June 2025)

### What's New
- **Favorite Stations**: Save your go-to spots
  - Store up to 5 favorite stations
  - Drag & drop to reorder
  - Quick access from home screen
  - Saved automatically

- **Nearest Station**: Find the closest spot automatically
  - Uses your location to find nearby stations
  - Turn on/off in settings
  - Works with widgets

- **iPad Support**: Optimized for larger screens
  - All orientations supported
  - Better layout on iPad

---

## Version 2.6 (May 2025)

### What's New
- **Sunrise & Sunset Times**: Plan your sessions around daylight
  - See sunrise and sunset for each day
  - Twilight times included
  - Beautiful gradient visualization
  - Know exactly how much daylight you have

### Improvements
- **Better Wave Timeline**: Automatically scrolls to current time
- **Improved Charts**: Better wave frequency visualization

---

## Version 2.5 (May 2025)

### What's New
- **Schedule Change Alerts**: Never miss a schedule update
  - Automatic detection of summer/winter schedules
  - 30-day advance notice
  - Fun seasonal messages
  - Works for all Swiss lakes

---

## Version 2.4 (May 2025)

### Improvements
- **3-Day Ship Forecast**: See which ships are coming for the next 3 days
- **Better Caching**: More reliable ship information

---

## Version 2.3 (May 2025)

### What's New
- **Ship Names**: Know which ship is coming (Lake Zurich)
  - See the actual ship name for each departure
  - Wave rating icons (1-3 waves)
  - Updates automatically every day
  - Know which ships make the best waves

---

## Version 2.2 (April 2025)

### What's New
- **Interactive Map**: See all stations on a map
  - Detailed water navigation maps
  - Ferry routes overlay
  - Clustered stations for better overview
  - Works offline with automatic caching
  - Shows your current location
  - Light and dark mode support

---

## Version 2.1 (March 2025)

### Improvements
- **Better Notifications**: More reliable notification delivery
  - Improved notification management
  - Better cleanup after notifications
  - Enhanced background delivery

### Bug Fixes
- Fixed date not updating at midnight
- Fixed crash when swiping back from browser
- Improved scrolling behavior

---

## Version 2.0 (March 2025)

### Major Update
- **Light & Dark Mode**: Choose your preferred look
  - Full support for both themes
  - Flip device 180° to switch themes
  - Modern, clean design
  - Smooth transitions

- **Custom Notifications**: Get notified your way
  - Choose 3, 5, 10, or 15 minutes before waves
  - Multiple notification sounds
  - Works even when app is closed

- **Safety First**: Important safety information
  - Comprehensive safety guidelines
  - Shown on first launch
  - Always accessible via orange shield icon
  - Link to Swiss Pumpfoilers Code of Conduct

- **Weather Information**: Know the conditions
  - Real-time weather for all stations
  - Temperature with min/max values
  - Wind speed and direction
  - Atmospheric pressure trends
  - Weather for each departure time

### Improvements
- **Faster Loading**: Better caching and background loading
- **More Reliable**: Enhanced error handling

---

## Version 1.0 (February 2025)

### Initial Release
Welcome to NextWave! Your companion for wakethieving on Swiss lakes.

- **Real-Time Schedules**: Live boat departure times
- **All Swiss Lakes**: Coverage of major Swiss lakes
- **Station Selection**: Browse all ferry stations
- **Departure List**: Clear overview of upcoming departures
- **Route Information**: See route numbers and destinations
- **Date Navigation**: Browse different days
- **Notifications**: Get notified before waves arrive

---

## Links

- **Download NextWave**: [App Store](https://apps.apple.com/ch/app/nextwave/id6739363035)
- **GitHub Repository**: [github.com/pfederi/Next-Wave](https://github.com/pfederi/Next-Wave)
- **Community**: [Pumpfoiling Community](https://pumpfoiling.community)
