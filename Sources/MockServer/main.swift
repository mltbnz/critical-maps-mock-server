import Foundation
import Hummingbird
import Logging

// Print the startup banner immediately even when stdout is piped (e.g. Xcode).
setvbuf(stdout, nil, _IONBF, 0)

// MARK: - Configuration (env-overridable)

let env = ProcessInfo.processInfo.environment

func intEnv(_ key: String, default fallback: Int) -> Int {
  env[key].flatMap(Int.init) ?? fallback
}

func doubleEnv(_ key: String, default fallback: Double) -> Double {
  env[key].flatMap(Double.init) ?? fallback
}

let port = intEnv("PORT", default: 8080)
let riderCount = max(1, intEnv("RIDERS", default: 300))
let speedKmh = doubleEnv("SPEED_KMH", default: 15) // realistic Critical Mass pace
let speedMetersPerSecond = speedKmh / 3.6

let simulator = RideSimulator(
  riderCount: riderCount,
  speedMetersPerSecond: speedMetersPerSecond
)

// MARK: - Routes

let jsonEncoder = JSONEncoder()

func jsonResponse(_ data: Data, status: HTTPResponse.Status = .ok) -> Response {
  Response(
    status: status,
    headers: [.contentType: "application/json"],
    body: .init(byteBuffer: ByteBuffer(bytes: data))
  )
}

let router = Router()

// Log every incoming request, so you can confirm the app is polling this server.
router.add(middleware: LogRequestsMiddleware(.info))

// GET /locations → moving cluster of riders (integer microdegrees).
router.get("locations") { _, _ -> Response in
  let riders = simulator.riders()
  let data = try jsonEncoder.encode(riders)
  return jsonResponse(data)
}

// PUT /locations → accept the app's own posted location, acknowledge.
router.put("locations") { _, _ -> Response in
  let data = try jsonEncoder.encode(ApiResponseDTO(status: "ok"))
  return jsonResponse(data)
}

// MARK: - Boot

let app = Application(
  router: router,
  configuration: .init(address: .hostname("0.0.0.0", port: port))
)

print("""
🚲 Critical Maps mock server
   listening      http://localhost:\(port)
   riders         \(riderCount)
   speed          \(speedKmh) km/h (\(String(format: "%.2f", speedMetersPerSecond)) m/s)
   loop length    \(Int(simulator.route.totalLength.rounded())) m
   endpoints      GET /locations · PUT /locations
""")

try await app.runService()
