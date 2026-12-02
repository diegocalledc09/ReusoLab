import Foundation

@main
struct AuthValidation {
    static func main() async throws {
        precondition(SupabaseConfiguration.accepts("alumno@tecsup.edu.pe"))
        precondition(SupabaseConfiguration.accepts("  ALUMNO@TECSUP.EDU.PE  "))
        for invalid in ["@tecsup.edu.pe", "x@outlook.com", "x@tecsup.edu.pe.ejemplo.com", "x@@tecsup.edu.pe", "x @tecsup.edu.pe", "x@alumnos.tecsup.edu.pe"] {
            precondition(!SupabaseConfiguration.accepts(invalid), "Dominio aceptado incorrectamente")
        }
        precondition(SupabaseConfiguration.accepts("demo@gmail.com"))
        let id = UUID()
        let payload = """
        {"access_token":"test-access","refresh_token":"test-refresh","expires_in":3600,"user":{"id":"\(id)","email":"alumno@tecsup.edu.pe","email_confirmed_at":null}}
        """
        let session = try JSONDecoder().decode(AuthSession.self, from: Data(payload.utf8))
        precondition(session.user.id == id)
        precondition(session.user.email_confirmed_at == nil)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [GoogleTokenStub.self]
        let transport = URLSession(configuration: configuration)
        defer { transport.invalidateAndCancel() }
        let service = AuthService(transport: transport)
        let signedIn = try await service.signInWithGoogle(
            idToken: "valid", accessToken: "test-google-access", nonce: "original-nonce")
        precondition(signedIn.access_token == "supabase-session")
        for (token, expected) in [
            ("disabled", "desactivado"), ("domain", "no está permitido"),
            ("database", "No pudimos abrir tu cuenta"), ("rejected", "verificar tu cuenta")
        ] {
            do {
                _ = try await service.signInWithGoogle(
                    idToken: token, accessToken: "test-google-access", nonce: "original-nonce")
                preconditionFailure("Se aceptó una respuesta de error")
            } catch let failure as AuthFailure {
                precondition(failure.localizedDescription.contains(expected))
                precondition(!failure.localizedDescription.contains("detalle-interno"))
            }
        }
        print("PASS: intercambio simulado con Google y errores de proveedor, dominio, base de datos y token.")
        print("PASS: dominio institucional exacto, normalización y decodificación de sesión no verificada.")
    }
}

private final class GoogleTokenStub: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url, url.path == "/auth/v1/token", url.query == "grant_type=id_token",
              request.httpMethod == "POST" else { preconditionFailure("Ruta o método incorrectos") }
        var data = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 512)
            while true {
                let count = stream.read(&buffer, maxLength: buffer.count)
                precondition(count >= 0)
                if count == 0 { break }
                data.append(contentsOf: buffer.prefix(count))
            }
        }
        let fields = try? JSONDecoder().decode([String: String].self, from: data)
        precondition(fields?["provider"] == "google" && fields?["nonce"] == "original-nonce")
        precondition(fields?["access_token"] == "test-google-access")
        let status: Int
        let payload: String
        switch fields?["id_token"] {
        case "valid":
            status = 200
            payload = #"{"access_token":"supabase-session","refresh_token":"test-refresh","expires_in":3600,"user":{"id":"00000000-0000-0000-0000-000000000001"}}"#
        case "disabled":
            status = 400
            payload = #"{"error_code":"provider_disabled","msg":"detalle-interno"}"#
        case "domain":
            status = 403
            payload = #"{"error_code":"email_address_not_authorized","msg":"detalle-interno"}"#
        case "database":
            status = 500
            payload = #"{"msg":"Database error saving new user: detalle-interno"}"#
        case "rejected":
            status = 401
            payload = #"{"msg":"detalle-interno"}"#
        default:
            preconditionFailure("Falta el ID token de la prueba")
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(payload.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
