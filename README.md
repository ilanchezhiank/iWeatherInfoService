# iWeatherInfoService

A macOS weather monitor built with SwiftUI, SwiftData, MapKit, and XPC. A
per-user LaunchAgent fetches weather from Open-Meteo and keeps a local history
for up to five places.

## Features

- Start and stop the LaunchAgent from the main app.
- Search Maps for a city or address and add up to five distinct places.
- Fetch temperature, precipitation, and wind speed for every saved place at
  agent startup, when the place list changes, and approximately every hour.
- Display the latest three observations per place in a table, with the local
  date and time of each fetch.
- Refresh the app's display through XPC polling every minute while the window
  is open. The agent continues fetching while the app is closed.

The app starts with Bangalore. Places can be added while the agent is stopped.
The app saves them locally and sends the complete list to the agent when it
connects. The agent stores its own copy and retains weather history across
stops and restarts.

## How it works

1. The app registers the per-user agent with `SMAppService` when **Start** is
   pressed. **Stop** unregisters it.
2. The app sends saved locations to the agent through the Mach service. The
   agent fetches each location's current conditions from Open-Meteo and saves
   successful observations in SwiftData.
3. The app requests the latest three records per place over XPC. SwiftUI updates
   the tables when the response arrives.

The two SwiftData stores live in
`~/Library/Application Support/com.igaaa.iWeatherInfoService.WeatherAgent/`.
`Places.store` holds the app's place list and `Weather.store` holds the
agent's locations and observations. Timestamps record when the agent fetched
the data.

## Project structure

| Directory | Purpose |
| --- | --- |
| `iWeatherInfoService` | SwiftUI app, place search, service controls, and XPC client |
| `WeatherUserAgent` | LaunchAgent, hourly fetch loop, SwiftData history, and XPC listener |
| `WeatherShared` | Shared XPC protocol, place and weather types, and Open-Meteo request builder |
| `iWeatherInfoServiceTests` | Unit tests for requests, decoding, validation, and history selection |

## Build and run

1. Open `iWeatherInfoService.xcodeproj` in Xcode.
2. Select the `iWeatherInfoService` scheme and set a valid signing team for
   both the app and `WeatherUserAgent`.
3. Run on macOS 15 or later and press **Start**.
4. If macOS requests approval, use **Open Login Items Settings** to enable the
   background item.

Service registration requires a signed app bundle containing the embedded
agent executable and LaunchAgent plist. Use **Add Place** to search for another
location. **Refresh** requests the latest saved observations immediately.

After rebuilding an already registered agent, use **Stop** and **Start** to
register the updated executable.

## Tests

Run the scheme's test action in Xcode, or use
`xcodebuild -project iWeatherInfoService.xcodeproj -scheme iWeatherInfoService test`.
The unit tests cover Open-Meteo request parameters, response decoding, place
validation, and selection of the latest records per place.

## Screenshot

<img width="880" height="800" alt="WeatherService" src="https://github.com/user-attachments/assets/c7c8f7a1-edf1-43a0-8a7f-28a79b2364b3" />

