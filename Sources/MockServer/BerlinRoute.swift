import Foundation

/// A geographic coordinate in decimal degrees.
struct Coord: Sendable {
  var latitude: Double
  var longitude: Double
}

/// A closed polyline route through central Berlin that riders travel along.
///
/// The waypoints form a ~2 km loop around the Tiergarten / Straße des 17. Juni,
/// near the Brandenburg Gate. The route is closed (the last point connects back
/// to the first). Distances are computed with the haversine formula so a position
/// can be resolved for any distance travelled along the loop.
struct BerlinRoute: Sendable {
  /// Ordered waypoints. The route is treated as closed: a final implicit segment
  /// connects `waypoints.last` back to `waypoints.first`.
  let waypoints: [Coord]

  /// Cumulative distance (meters) at the start of each segment, plus the total
  /// length as the final element. `cumulative[i]` is the distance from the start
  /// to `waypoints[i]`; `cumulative.last` is the full closed-loop length.
  private let cumulative: [Double]

  /// Total length of the closed loop in meters.
  var totalLength: Double { cumulative.last ?? 0 }

  init(waypoints: [Coord]) {
    self.waypoints = waypoints
    // Build cumulative distances, including the closing segment back to start.
    var sums: [Double] = [0]
    let closed = waypoints + [waypoints.first].compactMap { $0 }
    for i in 1..<closed.count {
      sums.append(sums[i - 1] + Self.haversine(closed[i - 1], closed[i]))
    }
    self.cumulative = sums
  }

  /// Resolve the coordinate at a given distance travelled along the loop.
  /// Distances outside `[0, totalLength)` are wrapped, so callers can pass an
  /// ever-increasing distance and the position will keep looping.
  func point(atDistance distance: Double) -> Coord {
    guard totalLength > 0 else { return waypoints.first ?? Coord(latitude: 0, longitude: 0) }
    let d = distance.truncatingRemainder(dividingBy: totalLength)
    let target = d < 0 ? d + totalLength : d

    // Find the segment [i, i+1] containing `target`.
    let closed = waypoints + [waypoints.first].compactMap { $0 }
    for i in 1..<cumulative.count where cumulative[i] >= target {
      let segStart = cumulative[i - 1]
      let segLength = cumulative[i] - segStart
      let t = segLength > 0 ? (target - segStart) / segLength : 0
      return Self.interpolate(closed[i - 1], closed[i], t)
    }
    return waypoints.first ?? Coord(latitude: 0, longitude: 0)
  }

  // MARK: - Geometry helpers

  /// Great-circle distance between two coordinates in meters.
  static func haversine(_ a: Coord, _ b: Coord) -> Double {
    let earthRadius = 6_371_000.0
    let lat1 = a.latitude * .pi / 180
    let lat2 = b.latitude * .pi / 180
    let dLat = (b.latitude - a.latitude) * .pi / 180
    let dLon = (b.longitude - a.longitude) * .pi / 180
    let h = sin(dLat / 2) * sin(dLat / 2)
      + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
    return 2 * earthRadius * asin(min(1, sqrt(h)))
  }

  /// Linear interpolation between two nearby coordinates (fine for ~hundreds of meters).
  static func interpolate(_ a: Coord, _ b: Coord, _ t: Double) -> Coord {
    Coord(
      latitude: a.latitude + (b.latitude - a.latitude) * t,
      longitude: a.longitude + (b.longitude - a.longitude) * t
    )
  }
}

extension BerlinRoute {
  /// A ~2 km closed loop around the Tiergarten / Straße des 17. Juni in central Berlin.
  static let tiergartenLoop = BerlinRoute(waypoints: [
    Coord(latitude: 52.51700, longitude: 13.36100), // NW – Tiergarten
    Coord(latitude: 52.51720, longitude: 13.36500),
    Coord(latitude: 52.51700, longitude: 13.36900), // NE – near Brandenburger Tor
    Coord(latitude: 52.51500, longitude: 13.37050),
    Coord(latitude: 52.51300, longitude: 13.36900), // SE
    Coord(latitude: 52.51280, longitude: 13.36500),
    Coord(latitude: 52.51300, longitude: 13.36100), // SW
    Coord(latitude: 52.51500, longitude: 13.35950)  // W – near Siegessäule axis
  ])
}
