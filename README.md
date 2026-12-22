# iWeatherInfoService

A macOS SwiftUI app with a per-user LaunchAgent. Use **Start** to register the
agent and **Stop** to unregister it. If macOS requests approval, use **Open
Login Items Settings** to enable the background item.

The agent fetches Bangalore weather from Open-Meteo at startup and every 60
minutes while running. Successful observations are appended to a SwiftData
store at `~/Library/Application Support/com.igaaa.iWeatherInfoService.WeatherAgent/Weather.store`.
The app requests the latest observation for each place over the agent's Mach
service using XPC and displays the fetch timestamp in the local time zone.
The app checks for new observations every minute while its window is open.
Existing observations remain available after stopping and restarting the agent.

## Build and run

Open `iWeatherInfoService.xcodeproj` in Xcode and run the
`iWeatherInfoService` scheme on macOS 15 or later. Set a valid signing team
for both the app and agent. Service registration requires a properly signed app
bundle containing the embedded executable and LaunchAgent plist. macOS may
require background item approval.

Run the unit tests with the scheme's test action. They cover the Open-Meteo
request parameters, response decoding, and timestamped XPC payload.
