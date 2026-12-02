import Foundation

struct AuthUser: Codable {
  let id: UUID
  let email: String?
  let email_confirmed_at: String?
}
struct AuthSession: Codable {
  let access_token: String
  let refresh_token: String
  let expires_in: Double
  let user: AuthUser
}
struct UserProfile: Codable, Identifiable {
  let id: UUID
  let full_name: String
  let email: String
  let institution: String
}
