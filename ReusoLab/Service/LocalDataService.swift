import Foundation

/// Solo lee y escribe el archivo local. No conoce vistas ni navegación.
struct LocalDataService {
  let url: URL

  init(url: URL = URL.documentsDirectory.appending(path: "reusolab-demo.json")) {
    self.url = url
  }

  func load() throws -> LocalData? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return try JSONDecoder().decode(LocalData.self, from: Data(contentsOf: url))
  }

  func save(_ data: LocalData) throws {
    try JSONEncoder().encode(data).write(to: url, options: .atomic)
  }
}
