import SwiftUI
import UIKit
import Security

// Integración del acceso a Panther Servidor y catálogo de patches .3105.
// Los componentes avanzados del proyecto original requieren una migración nativa separada.
@MainActor
final class PantherHubSession: ObservableObject {
    @Published var signedIn = false
    @Published var busy = false
    @Published var message = ""
    @Published var patches: [PantherHubPatch] = []
    @Published var expiration: Date?
    @Published var permanent = false
    private var token: String?
    private var currentKey: String?
    private let base = "https://panther-servidor.onrender.com"
    private let service = "PantherIOS.ActiveLicense"
    private let account = "current-device"

    private var deviceID: String { UIDevice.current.identifierForVendor?.uuidString ?? "unavailable-device" }

    private func keychainWrite(_ value: String?) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        guard let value else { return }
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    func restore() async {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var object: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &object) == errSecSuccess,
           let data = object as? Data,
           let key = String(data: data, encoding: .utf8) {
            await activate(key)
        }
    }

    private func request(_ path: String, key: String? = nil) async throws -> (Data, Int) {
        guard let url = URL(string: base + path) else { throw PantherHubError.invalidURL }
        var req = URLRequest(url: url)
        req.timeoutInterval = 30
        if let key {
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "key": key, "device_id": deviceID
            ])
        } else if let token {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else {
            throw PantherHubError.unauthorized
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else { throw PantherHubError.invalidResponse }
        return (data, http.statusCode)
    }

    private func describe(_ data: Data, status: Int) -> String {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        switch json?["error"] as? String {
        case "invalid_key": return "La key no existe."
        case "device_mismatch": return "Esta key pertenece a otro dispositivo."
        case "revoked": return "Esta key fue revocada."
        case "expired": return "Esta key ha vencido."
        case "not_activated": return "La key todavía no está activada."
        default: return "Error del servidor: HTTP \(status)."
        }
    }

    func activate(_ entered: String) async {
        let key = entered.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let (data, status) = try await request("/v1/activate", key: key)
            guard (200...299).contains(status) else { message = describe(data, status: status); return }
            let activation = try JSONDecoder().decode(PantherHubActivation.self, from: data)
            guard !activation.token.isEmpty,
                  activation.permanent == true || activation.expiration != nil else {
                message = "El servidor no devolvió una licencia válida."
                return
            }
            guard activation.permanent == true || (activation.expiration ?? .distantPast) > Date() else {
                message = "La key ha vencido."
                return
            }
            currentKey = key
            token = activation.token
            expiration = activation.expiration
            permanent = activation.permanent == true
            signedIn = true
            keychainWrite(key)
            message = ""
            await refresh()
        } catch {
            message = "No se pudo validar: \(error.localizedDescription)"
        }
    }

    func refresh() async {
        guard signedIn, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            let (data, status) = try await request("/v1/patches")
            guard (200...299).contains(status) else { message = describe(data, status: status); return }
            patches = try JSONDecoder().decode(PantherHubCatalog.self, from: data).patches
            message = patches.isEmpty ? "No hay patches publicados." : ""
        } catch { message = "No se pudo cargar el catálogo: \(error.localizedDescription)" }
    }

    func download(_ patch: PantherHubPatch) async throws -> URL {
        guard signedIn, let escaped = patch.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw PantherHubError.unauthorized
        }
        let (data, status) = try await request("/v1/patches/\(escaped)/download")
        guard (200...299).contains(status) else {
            throw PantherHubError.server(describe(data, status: status))
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("PantherPatches")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let output = directory.appendingPathComponent(UUID().uuidString + ".3105")
        try data.write(to: output, options: .atomic)
        return output
    }

    func logout() {
        keychainWrite(nil)
        signedIn = false
        token = nil
        currentKey = nil
        expiration = nil
        patches = []
        message = ""
    }
}
private enum PantherHubError: LocalizedError {
    case invalidURL, invalidResponse, unauthorized, server(String)
    var errorDescription: String? {
        switch self {
        case .invalidURL: return "URL inválida."
        case .invalidResponse: return "Respuesta inválida."
        case .unauthorized: return "Se necesita una key válida."
        case .server(let text): return text
        }
    }
}
private struct PantherHubActivation: Decodable {
    let token: String
    let expires_at: String?
    let permanent: Bool?
    var expiration: Date? {
        guard let expires_at else { return nil }
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: expires_at) { return date }
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: expires_at)
    }
}
private struct PantherHubCatalog: Decodable { let patches: [PantherHubPatch] }
struct PantherHubPatch: Decodable, Identifiable {
    let id: String
    let name: String
    let description: String?
    let category: String?
    let version: String?
    private enum CodingKeys: String, CodingKey { case id, name, description, category, version }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        if let string = try? container.decode(String.self, forKey: .version) { version = string }
        else if let number = try? container.decode(Int.self, forKey: .version) { version = String(number) }
        else { version = nil }
    }
}

struct PantherPatchesTab: View {
    @StateObject private var session = PantherHubSession()
    @State private var key = ""
    @State private var downloaded: URL?
    @State private var downloadingID: String?
    @State private var started = false
    private let order = ["Head", "Cuello", "Pecho", "Cintura"]

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [.black, Color(red: 0.03, green: 0.07, blue: 0.20), .black],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 18) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 48))
                            .foregroundStyle(.cyan)
                        Text("Panther iOS")
                            .font(.largeTitle.bold())
                            .foregroundStyle(.white)
                        if !session.signedIn {
                            Text("Acceso con key de Panther Servidor")
                                .foregroundStyle(.secondary)
                            TextField("Pega tu key", text: $key)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .textContentType(.password)
                                .padding()
                                .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.white)
                            Button("Entrar") {
                                Task { await session.activate(key) }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(session.busy || key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        } else {
                            Text(session.permanent ? "Licencia permanente" :
                                "Válida hasta: \(session.expiration?.formatted(date: .abbreviated, time: .shortened) ?? "—")")
                                .font(.footnote)
                                .foregroundStyle(.green)
                            ForEach(session.patches.sorted {
                                let a = order.firstIndex(of: $0.category ?? "") ?? 99
                                let b = order.firstIndex(of: $1.category ?? "") ?? 99
                                return a == b ? $0.name < $1.name : a < b
                            }) { patch in
                                Button {
                                    Task {
                                        downloadingID = patch.id
                                        defer { downloadingID = nil }
                                        do {
                                            downloaded = try await session.download(patch)
                                        } catch {
                                            session.message = error.localizedDescription
                                        }
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: "shippingbox.fill")
                                            .foregroundStyle(.cyan)
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(patch.name).font(.headline)
                                            Text(patch.category ?? "Patch")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "arrow.down.circle")
                                    }
                                    .padding()
                                    .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                                }
                                .buttonStyle(.plain)
                                .disabled(downloadingID != nil)
                            }
                            if let downloaded {
                                ShareLink(item: downloaded) {
                                    Label("Compartir archivo .3105", systemImage: "square.and.arrow.up")
                                }
                                .buttonStyle(.borderedProminent)
                            }
                            HStack {
                                Button("Actualizar patches") { Task { await session.refresh() } }
                                Spacer()
                                Button("Cerrar sesión") { session.logout(); downloaded = nil }
                                    .foregroundStyle(.red)
                            }
                            .font(.footnote)
                        }
                        if session.busy || downloadingID != nil { ProgressView() }
                        if !session.message.isEmpty {
                            Text(session.message).font(.footnote).foregroundStyle(.orange)
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationBarHidden(true)
        }
        .statusBarHidden(true)
        .task {
            guard !started else { return }
            started = true
            await session.restore()
        }
    }
}
