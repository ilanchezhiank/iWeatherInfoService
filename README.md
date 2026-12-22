# iWeatherInfoService

A macOS SwiftUI app with a per-user LaunchAgent. Use **Start** to register the
agent and **Stop** to unregister it. If macOS requests approval, use **Open
Login Items Settings** to enable the background item.

The app starts with Bangalore. Use **Add Place** to search Maps for a city or
address and save up to five distinct places. The app saves the place list in
SwiftData, including when the agent is stopped, and sends it to the agent over
XPC when the agent is enabled. The agent persists its own copy of the list.

The agent fetches weather for all saved places from Open-Meteo at startup,
when the list changes, and every 60 minutes while running. Successful observations are appended to a SwiftData
store at `~/Library/Application Support/com.igaaa.iWeatherInfoService.WeatherAgent/Weather.store`.
The app requests the latest three observations per place over the agent's Mach
service using XPC and displays them in tables with timestamps in the local time zone.
The app checks for new observations every minute while its window is open.
Existing observations remain available after stopping and restarting the agent.

## Build and run

Open `iWeatherInfoService.xcodeproj` in Xcode and run the
`iWeatherInfoService` scheme on macOS 15 or later. Set a valid signing team
for both the app and agent. Service registration requires a properly signed app
bundle containing the embedded executable and LaunchAgent plist. macOS may
require background item approval.

After rebuilding an already registered agent, use **Stop** and **Start** to
register the updated executable.

Run the unit tests with the scheme's test action. They cover the Open-Meteo
request parameters, response decoding, place validation, and history selection.

## Screenshot

<img width="880" height="800" alt="WeatherService" src="https://github.com/user-attachments/assets/c7c8f7a1-edf1-43a0-8a7f-28a79b2364b3" />

