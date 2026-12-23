//
//  iWeatherInfoServiceApp.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import SwiftUI

@main
struct iWeatherInfoServiceApp: App {
    @StateObject private var model = WeatherViewModel()

    var body: some Scene {
        Window("Weather monitor", id: "weather-monitor") {
            ContentView(model: model)
        }
    }
}
