import Foundation

/// A rider as the Critical Maps app expects it from `GET /locations`.
///
/// The app decodes `latitude`/`longitude` as integer **microdegrees** (decimal
/// degrees × 1_000_000) and divides by `locationFactor` (1_000_000) on its side.
/// See `Rider` in `CriticalMapsKit/Sources/SharedModels/Rider.swift`.
struct RiderDTO: Encodable, Sendable {
  let device: String
  let coordinate: Coord
  let timestamp: Double
  let name: String?
  let color: String?

  enum CodingKeys: String, CodingKey {
    case device, latitude, longitude, timestamp, name, color
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(device, forKey: .device)
    try container.encode(Int((coordinate.latitude * 1_000_000).rounded()), forKey: .latitude)
    try container.encode(Int((coordinate.longitude * 1_000_000).rounded()), forKey: .longitude)
    try container.encode(timestamp, forKey: .timestamp)
    try container.encodeIfPresent(name, forKey: .name)
    try container.encodeIfPresent(color, forKey: .color)
  }
}

/// Response body for `PUT /locations` — mirrors the app's `ApiResponse`.
struct ApiResponseDTO: Encodable, Sendable {
  let status: String
}
