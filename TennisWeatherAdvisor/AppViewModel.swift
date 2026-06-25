import Foundation
import MapKit


@MainActor
class AppViewModel: ObservableObject {

    @Published var courtName: String = ""
    @Published var result: WeatherResult? = nil
    @Published var isLoading: Bool = false
    @Published var errorText: String = ""

    func searchCourt() {

        let searchText = courtName.trimmingCharacters(in: .whitespacesAndNewlines)

        // Don't search if textbox is empty
        guard !searchText.isEmpty else {
            self.result = nil
            self.errorText = ""
            self.isLoading = false
            return
        }

        self.result = nil
        self.isLoading = true
        self.errorText = ""

        print("🔍 Searching:", searchText)

        let request = MKLocalSearch.Request()

        request.naturalLanguageQuery = "tennis court \(searchText)"

        MKLocalSearch(request: request).start { [weak self] response, error in
            guard let self = self else { return }

            if let error = error {

                print("❌ Search error:", error.localizedDescription)

                Task { @MainActor in
                    self.isLoading = false
                    self.errorText = "Search failed"
                }

                return
            }

            guard let items = response?.mapItems,
                  !items.isEmpty else {

                Task { @MainActor in
                    self.isLoading = false
                    self.errorText = "❌ Court not found"
                }

                return
            }

            print("Results count:", items.count)

            // Exact match
            let exactMatch = items.first {
                ($0.name ?? "").lowercased().contains(searchText.lowercased())
            }

            let tennisCourts = items.filter { self.isTennisCourt($0) }

            guard let best =
                    exactMatch ??
                    tennisCourts.first ??
                    self.findNearestTennisCourt(from: items) else {

                Task { @MainActor in
                    self.isLoading = false
                    self.errorText = "❌ No tennis court found"
                }
                return
            }


            let lat = best.placemark.coordinate.latitude
            let lon = best.placemark.coordinate.longitude

            let name = best.name ?? searchText

            let city = best.placemark.locality ?? "Unknown City"
            let state = best.placemark.administrativeArea ?? ""

            print("📍 Selected Court:", name)
            print("📍 City:", city)
            print("📍 State:", state)
            print("📍 Latitude:", lat)
            print("📍 Longitude:", lon)

            self.fetchWeather(
                lat: lat,
                lon: lon,
                name: name,
                cityState: "\(city), \(state)"
            )
        }
    }
    
    func isTennisCourt(_ item: MKMapItem) -> Bool {

        let name = (item.name ?? "").lowercased()

        let keywords = [
            "tennis",
            "tennis center",
            "tennis court",
            "tennis club",
            "racquet",
            "racket"
        ]

        return keywords.contains { keyword in
            name.contains(keyword)
        }
    }

    func fetchWeather(lat: Double, lon: Double, name: String, cityState: String) {

       
        let urlString =
        "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,wind_speed_10m,precipitation&hourly=precipitation_probability&temperature_unit=fahrenheit&wind_speed_unit=mph"
        

        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self else { return }

            guard let data = data else { return }

            do {
                let weather = try JSONDecoder().decode(WeatherResponse.self, from: data)

                let temp = Int(weather.current.temperature_2m)
                let wind = Int(weather.current.wind_speed_10m)
        
                let currentPrecipitation = weather.current.precipitation ?? 0
            
                let rainProbability = weather.hourly.precipitation_probability.first ?? 0
                let rain = Int(rainProbability)

                print("Current Precipitation:", currentPrecipitation)
                print("Rain Probability:", rainProbability)

                let score = calculateScore(
                    rainProbability: Double(rainProbability),
                    currentPrecipitation: currentPrecipitation,
                    wind: Double(wind),
                    temp: Double(temp)
                )
                

                let status: String

                if currentPrecipitation > 0.1 {
                    status = "🌧 RAINING NOW"
                } else if score >= 80 {
                    status = "✅ GREAT TO PLAY"
                } else if score >= 50 {
                    status = "⚠️ PLAY WITH CAUTION"
                } else {
                    status = "❌ DON'T PLAY"
                }

                Task { @MainActor in
                    self.isLoading = false

                    self.result = WeatherResult(
                        location: name,
                        cityState: cityState,
                        temp: temp,
                        wind: wind,
                        rain: rain,
                        score: score,
                        status: status
                    )

                    print("✅ UI STATE UPDATED")
                }

            } catch {
                Task { @MainActor in
                    self.isLoading = false
                    self.errorText = "Weather decode error"
                }
            }

        }.resume()
    }

    func calculateScore(
        rainProbability: Double,
        currentPrecipitation: Double,
        wind: Double,
        temp: Double
    ) -> Int {

        var score = 100

        // 🌧 Rain (highest priority)
        if currentPrecipitation > 0.1 {
            return 0
        }

        if rainProbability > 70 {
            score -= 40
        } else if rainProbability > 40 {
            score -= 20
        }

        // 💨 Wind (smooth penalty)
        if wind > 20 {
            score -= 30
        } else if wind > 15 {
            score -= 20
        } else if wind > 10 {
            score -= 10
        }

        // 🌡 Temperature in Fahrenheit
        if temp >= 65 && temp <= 90 {
            score += 0
        } else if temp >= 50 && temp <= 100 {
            score -= 10
        } else {
            score -= 20
        }

        return max(score, 0)
    }
    
    func findNearestTennisCourt(from items: [MKMapItem]) -> MKMapItem? {

        let tennisKeywords = [
            "tennis",
            "tennis center",
            "tennis court",
            "tennis club",
            "racquet",
            "racket",
            "athletic",
            "sports"
        ]

        return items.first { item in

            let name = (item.name ?? "").lowercased()

            return tennisKeywords.contains {
                name.contains($0)
            }
        }
    }
}


