import SwiftUI
import MapKit

struct ContentView: View {

    @State private var courtName = ""
    @State private var result: WeatherResult?
    @State private var isLoading = false
    @State private var errorText = ""

    var body: some View {

        ZStack {
            LinearGradient(
                colors: [.blue.opacity(0.9), .white],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {

                header
                searchBox
                searchButton

                if isLoading {
                    ProgressView("Analyzing court...")
                        .padding()
                }

                if let result = result {
                    resultCard(result)
                }

                if !errorText.isEmpty {
                    Text(errorText)
                        .foregroundColor(.red)
                        .padding()
                }

                Spacer()
            }
            .padding()
        }
    }

    // MARK: HEADER
    var header: some View {
        VStack(spacing: 4) {
            Text("🎾 Tennis Weather ")
                .font(.largeTitle)
                .bold()
                .foregroundColor(.white)

            Text("Know before you play")
                .foregroundColor(.white.opacity(0.8))
        }
        .padding(.top, 20)
    }

    // MARK: SEARCH BOX
    var searchBox: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.gray)

            TextField("Search tennis court...", text: $courtName)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .shadow(radius: 4)
    }

    // MARK: BUTTON
    var searchButton: some View {
        Button(action: searchCourt) {
            Text("Check Playability")
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.black)
                .foregroundColor(.white)
                .cornerRadius(12)
        }
    }
    
    func resultCard(_ data: WeatherResult) -> some View {

        let color: Color =
            data.score > 70 ? .green :
            data.score > 40 ? .orange : .red

        return VStack(spacing: 12) {

            Text(data.location)
                .font(.headline)

            Text(data.cityState)
                .font(.subheadline)
                .foregroundColor(.gray)

            Divider()

            HStack {
                Text("🌡 \(data.temp)°F")
                Text("💨 \(data.wind) mph")
                Text("🌧 \(data.rain)%")
            }
            .font(.caption)

            Divider()

            ZStack {
                Circle()
                    .stroke(color.opacity(0.2), lineWidth: 14)

                Circle()
                    .trim(from: 0, to: CGFloat(data.score) / 100)
                    .stroke(color, lineWidth: 14)
                    .rotationEffect(.degrees(-90))

                Text("\(data.score)")
                    .font(.title)
                    .bold()
            }
            .frame(width: 110, height: 110)

            Text(data.status)
                .font(.title2)
                .bold()
                .foregroundColor(color)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(20)
        .shadow(radius: 10)
    }

    // MARK: SEARCH COURT (FIXED LOGIC)
    func searchCourt() {

        errorText = ""
        result = nil
        isLoading = true

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "tennis court \(courtName)"

        MKLocalSearch(request: request).start { response, _ in

            guard let items = response?.mapItems, !items.isEmpty else {
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.errorText = "❌ No tennis court found"
                }
                return
            }

            // 🔥 IMPROVED RANKING (FIX FOR MCFARLIN ISSUE)
            let ranked = items.sorted { a, b in
                scoreMatch(a) > scoreMatch(b)
            }

            guard let bestMatch = ranked.first else {
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.errorText = "❌ No valid court found"
                }
                return
            }

            if !isTennisPlace(bestMatch) {
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.errorText = "❌ Not a tennis court"
                }
                return
            }

            let lat = bestMatch.placemark.coordinate.latitude
            let lon = bestMatch.placemark.coordinate.longitude

            let name = bestMatch.name ?? courtName

            let city = bestMatch.placemark.locality ?? "Unknown City"
            let state = bestMatch.placemark.administrativeArea ?? ""

            fetchWeather(
                lat: lat,
                lon: lon,
                name: name,
                cityState: "\(city), \(state)"
            )
        }
    }

    // MARK: SCORE MATCH (IMPORTANT FIX)
    func scoreMatch(_ item: MKMapItem) -> Int {

        let name = (item.name ?? "").lowercased()
        let query = courtName.lowercased()

        var score = 0

        // exact match boost (VERY IMPORTANT)
        if name.contains(query) {
            score += 200
        }

        // UTSA fix
        if query.contains("utsa") && name.contains("utsa") {
            score += 300
        }

        // tennis boost
        if name.contains("tennis") {
            score += 50
        }

        return score
    }

    // MARK: VALIDATION
    func isTennisPlace(_ item: MKMapItem) -> Bool {

        let name = (item.name ?? "").lowercased()

        return [
            "tennis",
            "tennis center",
            "tennis court",
            "tennis club",
            "racquet",
            "sports",
            "athletic",
            "brennan high school",
            "UTH Tennis Courts"
        ].contains { name.contains($0) }
    }

    // MARK: WEATHER API
    func fetchWeather(lat: Double, lon: Double, name: String, cityState: String) {

        let urlString =
        "https://api.open-meteo.com/v1/forecast?latitude=\(lat)&longitude=\(lon)&current=temperature_2m,wind_speed_10m&hourly=precipitation_probability"

        guard let url = URL(string: urlString) else { return }

        URLSession.shared.dataTask(with: url) { data, _, _ in

            guard let data = data else { return }

            do {
                let weather = try JSONDecoder().decode(WeatherResponse.self, from: data)

                let temp = Int(weather.current.temperature_2m)
                let wind = Int(weather.current.wind_speed_10m)
                let rain = Int(weather.hourly.precipitation_probability.first ?? 0)

                let score = calculateScore(rain: Double(rain), wind: Double(wind), temp: Double(temp))

                let status =
                    score > 70 ? "✅ PLAY" :
                    score > 40 ? "⚠️ RISKY" :
                    "❌ DON'T PLAY"

                DispatchQueue.main.async {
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
                }

            } catch {
                DispatchQueue.main.async {
                    self.isLoading = false
                    self.errorText = "❌ Weather error"
                }
            }

        }.resume()
    }

    func calculateScore(rain: Double, wind: Double, temp: Double) -> Int {
        var score = 100
        if rain > 40 { score -= 50 }
        if wind > 20 { score -= 30 }
        if temp > 100 { score -= 20 }
        return max(score, 0)
    }
}

// MARK: MODEL
struct WeatherResult {
    let location: String
    let cityState: String
    let temp: Int
    let wind: Int
    let rain: Int
    let score: Int
    let status: String
}

struct WeatherResponse: Codable {
    let current: CurrentWeather
    let hourly: HourlyWeather
}

struct CurrentWeather: Codable {
    let temperature_2m: Double
    let wind_speed_10m: Double
}

struct HourlyWeather: Codable {
    let precipitation_probability: [Double]
}
