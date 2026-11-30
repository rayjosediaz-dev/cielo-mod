import SwiftUI
import UniformTypeIdentifiers
import PhotosUI

@main struct PantherSky: App { var body: some Scene { WindowGroup { Editor() } } }
struct Editor: View {
 @State private var map: URL?
 @State private var photo: PhotosPickerItem?
 @State private var image: Data?
 @State private var output: URL?
 @State private var importing = false
 @State private var busy = false
 @State private var status = "Selecciona tu mapa y una imagen."
 @AppStorage("server") private var server = ""
 var body: some View {
  NavigationStack { ScrollView { VStack(spacing: 18) {
   Image(systemName: "photo.on.rectangle.angled").font(.system(size: 54)).foregroundStyle(.blue)
   Text("Panther Sky Editor").font(.largeTitle.bold())
   Text("Editor de texturas Unity · iOS").foregroundStyle(.secondary)
   Button { importing = true } label: { tile("Importar archivo", map?.lastPathComponent ?? "Seleccionar mapa original", "folder") }.disabled(busy)
   PhotosPicker(selection: $photo, matching: .images) { tile("Importar imagen", image == nil ? "Seleccionar foto" : "Imagen preparada", "photo.badge.plus") }.disabled(busy)
   if let image, let preview = UIImage(data: image) { Image(uiImage: preview).resizable().scaledToFit().frame(maxHeight: 150).clipShape(RoundedRectangle(cornerRadius: 12)) }
   Button { Task { await replace() } } label: { tile("Reemplazar imágenes", "Procesar texturas del cielo", "arrow.triangle.2.circlepath") }.disabled(map == nil || image == nil || busy)
   if let output { ShareLink(item: output) { tile("Compartir archivo", output.lastPathComponent, "square.and.arrow.up") } } else { tile("Compartir archivo", "Disponible después del reemplazo", "square.and.arrow.up").opacity(0.4) }
   if busy { ProgressView() }
   Text(status).font(.footnote).foregroundStyle(.secondary)
   DisclosureGroup("Configuración del servidor") { TextField("https://tu-servidor.example", text: $server).textInputAutocapitalization(.never).keyboardType(.URL).textFieldStyle(.roundedBorder); Text("El mapa y la foto se envían al servidor configurado para procesarlos.").font(.caption) }
  }.padding() }.background(Color(red: 0.05, green: 0.08, blue: 0.13)) }.preferredColorScheme(.dark)
  .fileImporter(isPresented: $importing, allowedContentTypes: [.data], allowsMultipleSelection: false) { result in
   do { guard let url = try result.get().first else { return }; let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }; let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); let copy = dir.appendingPathComponent(url.lastPathComponent); try FileManager.default.copyItem(at: url, to: copy); map = copy; output = nil; status = "Mapa importado." } catch { status = error.localizedDescription }
  }.onChange(of: photo) { _, item in Task { image = nil; output = nil; do { guard let data = try await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data), let png = ui.pngData() else { status = "Imagen no válida"; return }; image = png; status = "Imagen preparada." } catch { status = error.localizedDescription } } }
 }
 func tile(_ title: String, _ subtitle: String, _ icon: String) -> some View { HStack(spacing: 15) { Image(systemName: icon).font(.title2).foregroundStyle(.blue).frame(width: 32); VStack(alignment: .leading) { Text(title).font(.headline).foregroundStyle(.white); Text(subtitle).font(.caption).foregroundStyle(.secondary) }; Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary) }.padding().frame(maxWidth: .infinity).background(Color(red: 0.11, green: 0.17, blue: 0.25), in: RoundedRectangle(cornerRadius: 15)) }
 @MainActor func replace() async {
  guard let map, let image, let base = URL(string: server), base.scheme == "https", base.host != nil else { status = "Configura una URL HTTPS válida del servidor."; return }
  busy = true; output = nil; defer { busy = false }
  do { let boundary = UUID().uuidString; var body = Data(); func part(_ name: String, _ filename: String, _ bytes: Data) { body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\nContent-Type: application/octet-stream\r\n\r\n".utf8)); body.append(bytes); body.append(Data("\r\n".utf8)) }; part("bundle", "map.bundle", try Data(contentsOf: map)); part("image", "image.png", image); body.append(Data("--\(boundary)--\r\n".utf8)); var req = URLRequest(url: base.appendingPathComponent("replace")); req.httpMethod = "POST"; req.timeoutInterval = 180; req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type"); let (data, response) = try await URLSession.shared.upload(for: req, from: body); guard let http = response as? HTTPURLResponse, http.statusCode == 200, data.starts(with: Data("UnityFS".utf8)) else { status = String(data: data.prefix(1000), encoding: .utf8) ?? "Error de procesamiento"; return }; let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); let file = dir.appendingPathComponent(map.lastPathComponent); try data.write(to: file, options: .atomic); output = file; status = "Archivo generado. Texturas: \(http.value(forHTTPHeaderField: "X-Replaced") ?? "?")" } catch { status = error.localizedDescription }
 }
}
