import Foundation

struct WeatherResponse: Codable {
    let current: CurrentWeather
    let hourly: HourlyWeather
}

struct CurrentWeather: Codable {
    let temperature_2m: Double
    let wind_speed_10m: Double
    let precipitation: Double
}

struct HourlyWeather: Codable {
    let precipitation_probability: [Double]
}
