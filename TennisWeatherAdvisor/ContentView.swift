import SwiftUI

struct ContentView: View {

    @StateObject var vm = AppViewModel()

    var body: some View {

        ZStack {
            LinearGradient(
                colors: [.blue.opacity(0.9), .white],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 16) {

                Text("🎾 Tennis Weather Advisor")
                    .font(.title2)
                    .fontWeight(.bold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)

                TextField("Search tennis court...", text: $vm.courtName)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color.white)
                            .shadow(radius: 2)
                    )
                    .foregroundColor(.black)
                    .tint(.black)

                Button("Check Playability") {
                    vm.searchCourt()
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(Color.black)
                .foregroundColor(.white)
                .cornerRadius(10)

                if vm.isLoading {
                    ProgressView()
                }
                
                if let weather = vm.result {
                    ResultCardView(data: weather)
                        .id(UUID())
                }
                if !vm.errorText.isEmpty {
                    Text(vm.errorText)
                        .foregroundColor(.red)
                }

                Spacer()

            }
            .padding()
        }
    }
}

struct ResultCardView: View {

    let data: WeatherResult

    var body: some View {

        let color: Color =
            data.score > 80 ? .green :
            data.score > 50 ? .orange : .red

        VStack(spacing: 12) {

            Text("📍 \(data.location)")
                .font(.headline)

            Text(data.cityState)
                .foregroundColor(.gray)

            HStack {
                Text("🌡 \(String(data.temp))°F")
                Text("💨 \(String(data.wind)) mph")
                Text("🌧 \(String(data.rain))%")
            }
            .font(.caption)

            ZStack {
                Circle()
                    .stroke(color.opacity(0.2), lineWidth: 14)

                Circle()
                    .trim(from: 0, to: min(CGFloat(data.score) / 100, 0.99))
                    .stroke(color, lineWidth: 14)
                    .rotationEffect(.degrees(-90))

                Text("\(data.score)")
                    .font(.title)
                    .bold()
            }
            .frame(width: 110, height: 110)

            Text(data.status)
                .foregroundColor(color)
                .font(.headline)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(20)
        .shadow(radius: 10)
        .onAppear {
             print("Location:", data.location)
             print("Temp:", data.temp)
             print("Wind:", data.wind)
             print("Rain:", data.rain)
             print("Score:", data.score)
             print("Running build:",
                          Bundle.main.infoDictionary?["CFBundleVersion"] ?? "Unknown")

                    print("Version:",
                          Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "Unknown")
        }
    }
}
