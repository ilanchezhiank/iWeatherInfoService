# iWeatherInfoService

A macOS weather monitor built with SwiftUI, SwiftData, MapKit, and XPC. A
per-user LaunchAgent fetches weather from Open-Meteo and keeps a local history
for up to five places.

## Features

- Start and stop the LaunchAgent from the main app.
- Search Maps for a city or address and add up to five distinct places.
- Delete a place using the trash button beside its name. Confirming removes
  the place and its weather history.
- Fetch temperature, precipitation, and wind speed for every saved place at
  the start of each hour and when the place list changes.
- Display the latest three observations per place in a table, with the local
  date and time of each fetch.
- Refresh the app's display through XPC shortly after each hour begins.
  The agent continues fetching while the app is closed.

The app starts with no predefined places. Saved places remain available across
launches. Places can be added or deleted while the agent is stopped.
The app saves them locally and sends the complete list to the agent when it
connects. The agent stores its own copy and retains weather history across
stops and restarts.

## How it works

1. The app registers the per-user agent with `SMAppService` when **Start** is
   pressed. **Stop** unregisters it.
2. `launchd` starts the agent at the start of each hour using
   `StartCalendarInterval`. It also starts the agent on demand when the app
   connects to its Mach service. With `RunAtLoad` enabled, it also starts when
   loaded, including at registration or login. The agent exits after 15 seconds
   with no active work or connections.
3. The agent fetches current conditions from Open-Meteo when a place has no
   observation for the current hour. It also fetches when the place list
   changes. Successful observations are saved in SwiftData.
4. The app sends saved locations and requests the latest three records per
   place over XPC. SwiftUI updates the tables when the response arrives.

When a place is deleted, the app saves the updated list in SwiftData and
syncs it to the agent over XPC. The agent removes the place and its weather
records from its store. If the agent is stopped, the app syncs the change
when the agent is next enabled and the app connects.

The app refreshes shortly after each hour begins to limit launches of the
agent. Opening the app, adding or deleting a place, or pressing **Refresh**
can contact the agent immediately. If an hourly update is overdue, the app
marks the affected readings as potentially out of date.

If the Mac is asleep at a scheduled time, `launchd` combines missed calendar
events into one launch after wake. The agent checks for an observation in the
current hour and fetches when needed. Hourly updates depend on the Mac being
awake and connected to the network.

The two SwiftData stores live in
`~/Library/Application Support/com.igaaa.iWeatherInfoService.WeatherAgent/`.
`Places.store` holds the app's place list and `Weather.store` holds the
agent's locations and observations. Timestamps record when the agent fetched
the data.

## Project structure

| Directory | Purpose |
| --- | --- |
| `iWeatherInfoService` | SwiftUI app, place search, service controls, and XPC client |
| `WeatherUserAgent` | Scheduled LaunchAgent, SwiftData history, and XPC listener |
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
agent executable and LaunchAgent plist. The app and agent must use the same
Apple developer team. Both sides verify the peer's signing team and expected
identifier before accepting XPC messages. Use **Add Place** to search for another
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

