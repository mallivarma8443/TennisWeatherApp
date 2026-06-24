import Foundation

struct WeatherResult: Equatable {
    let location: String
    let cityState: String
    let temp: Int
    let wind: Int
    let rain: Int
    let score: Int
    let status: String
}
