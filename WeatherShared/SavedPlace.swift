//
//  SavedPlace.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import SwiftData

@Model
nonisolated final class SavedPlace {
    var id: String
    var name: String
    var latitude: Double
    var longitude: Double

    init(_ place: PlaceLocation) {
        id = place.id
        name = place.name
        latitude = place.latitude
        longitude = place.longitude
    }

    var location: PlaceLocation {
        PlaceLocation(id: id, name: name, latitude: latitude, longitude: longitude)
    }
}
