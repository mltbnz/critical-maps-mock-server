import Foundation

/// Generates a moving cluster of riders along a route, advancing purely by elapsed
/// wall-clock time so the ride progresses regardless of how often it is polled.
struct RideSimulator: Sendable {
  let route: BerlinRoute
  /// Number of riders in the cluster.
  let riderCount: Int
  /// Cluster head speed in meters per second.
  let speed: Double
  /// How far the cluster is spread out behind the head, in meters.
  let spread: Double
  /// Reference instant the ride started; elapsed time is measured from here.
  let startDate: Date

  init(
    route: BerlinRoute = .tiergartenLoop,
    riderCount: Int,
    speedMetersPerSecond: Double,
    spread: Double = 250,
    startDate: Date = Date()
  ) {
    self.route = route
    self.riderCount = riderCount
    self.speed = speedMetersPerSecond
    self.spread = spread
    self.startDate = startDate
  }

  /// The riders at a given instant (defaults to now).
  func riders(at date: Date = Date()) -> [RiderDTO] {
    let elapsed = date.timeIntervalSince(startDate)
    let headDistance = elapsed * speed
    let timestamp = date.timeIntervalSince1970

    return (0..<riderCount).map { i in
      // Evenly trail riders behind the head, plus a little deterministic jitter so
      // they don't sit exactly on a line. Everything stays within `spread` meters,
      // keeping the cluster dense enough to pass the app's ~250 m activity filter.
      let base = riderCount > 1 ? Double(i) / Double(riderCount) * spread : 0
      let alongJitter = (pseudoRandom(i, salt: 1) - 0.5) * 12 // ±6 m along the route
      let distance = headDistance - base - alongJitter

      var coord = route.point(atDistance: distance)

      // Small lateral scatter (±~12 m) so riders fan out across the street width.
      let latJitterMeters = (pseudoRandom(i, salt: 2) - 0.5) * 24
      let lonJitterMeters = (pseudoRandom(i, salt: 3) - 0.5) * 24
      coord.latitude += latJitterMeters / 111_000
      coord.longitude += lonJitterMeters / (111_000 * cos(coord.latitude * .pi / 180))

      return RiderDTO(
        device: deviceID(for: i),
        coordinate: coord,
        timestamp: timestamp,
        name: nil,
        color: nil
      )
    }
  }

  /// Stable, opaque device ID per rider index (persists across requests).
  private func deviceID(for index: Int) -> String {
    "mock-rider-\(String(format: "%04d", index))"
  }

  /// Deterministic value in [0, 1) from an index and salt. Cheap hash, stable per run.
  private func pseudoRandom(_ index: Int, salt: Int) -> Double {
    var x = UInt64(bitPattern: Int64(index &* 2_654_435_761 &+ salt &* 40_503))
    x ^= x >> 33
    x = x &* 0xff51_afd7_ed55_8ccd
    x ^= x >> 33
    return Double(x % 1_000_000) / 1_000_000
  }
}
