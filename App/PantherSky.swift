import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import UIKit
import ImageIO

@main struct PantherSky: App { var body: some Scene { WindowGroup { Editor() } } }
struct Editor: View {
 @State private var map: URL?
 @State private var image: Data?
 @State private var output: URL?
 @State private var importing = false
 @State private var pickingPhoto = false
 @State private var importingImage = false
 @State private var mapSize = ""
 @State private var busy = false
 @State private var status = "Selecciona tu mapa y una imagen."
 private let server = "https://panther-sky-weaver.lovable.app/api/public/sky/replace"
 var body: some View {
  ZStack { LinearGradient(colors: [.black, Color(red: 0.02, green: 0.09, blue: 0.22), .black], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea(); ScrollView { VStack(spacing: 12) {
   Image(systemName: "photo.on.rectangle.angled").font(.system(size: 48, weight: .bold)).foregroundStyle(.cyan).shadow(color: .blue, radius: 12)
   Text("Panther Sky Editor").font(.largeTitle.bold())
   Text("Editor de texturas Unity · iOS").foregroundStyle(.secondary)
   Button { importing = true } label: { tile("Importar archivo", map.map { $0.lastPathComponent + " · " + mapSize } ?? "Seleccionar mapa original", "folder") }.disabled(busy)
   Button { pickingPhoto = true } label: { tile("Importar imagen", image == nil ? "Seleccionar foto" : "Imagen preparada", "photo.badge.plus") }.disabled(busy)
   Button { importingImage = true } label: { tile("Imagen desde Archivos", "Importar JPG, PNG o HEIC", "doc.badge.plus") }.disabled(busy)
   if let image, let preview = UIImage(data: image) { Image(uiImage: preview).resizable().scaledToFit().frame(maxHeight: 150).clipShape(RoundedRectangle(cornerRadius: 12)) }
   Button { Task { await replace() } } label: { tile("Reemplazar imágenes", "Procesar texturas del cielo", "arrow.triangle.2.circlepath") }.disabled(map == nil || image == nil || busy)
   if let output { ShareLink(item: output) { tile("Compartir archivo", output.lastPathComponent, "square.and.arrow.up") } } else { tile("Compartir archivo", "Disponible después del reemplazo", "square.and.arrow.up").opacity(0.4) }
   if busy { ProgressView() }
   Text(status).font(.footnote).foregroundStyle(.secondary)
  }.padding(16).frame(maxWidth: .infinity) }.frame(maxWidth: .infinity, maxHeight: .infinity) }.preferredColorScheme(.dark).statusBarHidden(true)
  .fullScreenCover(isPresented: $importing) { FullDocumentPicker { result in
   importing = false
   switch result {
   case .success(let url):
    map = url; output = nil
    let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    mapSize = ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    status = "Mapa importado correctamente."
   case .failure(let error): status = "Error al importar: " + error.localizedDescription
   }
  }.ignoresSafeArea() }
  .fullScreenCover(isPresented: $importingImage) { FullDocumentPicker(types: [.image]) { result in
   importingImage = false
   do {
    let url = try result.get()
    let raw = try Data(contentsOf: url)
    guard let png = FullPhotoPicker.Coordinator.prepareImage(raw) else { throw CocoaError(.fileReadCorruptFile) }
    image = png; output = nil; status = "Imagen preparada desde Archivos."
   } catch { status = "Error de imagen: " + error.localizedDescription }
  }.ignoresSafeArea() }
  .fullScreenCover(isPresented: $pickingPhoto) { FullPhotoPicker { result in
   pickingPhoto = false
   switch result {
   case .success(let data): image = data; output = nil; status = "Imagen preparada."
   case .failure(let error): status = "Error de imagen: " + error.localizedDescription
   }
  }.ignoresSafeArea() }
 }
 func tile(_ title: String, _ subtitle: String, _ icon: String) -> some View { HStack(spacing: 15) { Image(systemName: icon).font(.title2).foregroundStyle(.cyan).frame(width: 32); VStack(alignment: .leading) { Text(title).font(.headline).foregroundStyle(.white); Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(2) }; Spacer(); Image(systemName: "chevron.right").foregroundStyle(.secondary) }.padding().frame(maxWidth: .infinity).background(Color(red: 0.03, green: 0.09, blue: 0.20), in: RoundedRectangle(cornerRadius: 15)).overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.cyan.opacity(0.65), lineWidth: 1)).shadow(color: .blue.opacity(0.25), radius: 5) }
 static func validOutput(_ data: Data, original: URL) -> Bool {
  if data.starts(with: Data("UnityFS".utf8)) { return true }
  guard original.pathExtension.lowercased() == "assets", data.count >= 48 else { return false }
  func be(_ offset: Int, _ count: Int) -> UInt64 {
   data.dropFirst(offset).prefix(count).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
  }
  let version = be(8, 4)
  if version == 22 { return be(24, 8) == UInt64(data.count) && be(32, 8) <= UInt64(data.count) }
  return (14...21).contains(version) && be(4, 4) == UInt64(data.count)
 }
 @MainActor func replace() async {
  guard let map, let image, let base = URL(string: server), base.scheme == "https", base.host != nil else { status = "Dirección de procesamiento inválida."; return }
  busy = true; output = nil; status = "Enviando mapa e imagen a Lovable…"; defer { busy = false }
  do { let boundary = UUID().uuidString; var body = Data(); func part(_ name: String, _ filename: String, _ bytes: Data) { body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\nContent-Type: application/octet-stream\r\n\r\n".utf8)); body.append(bytes); body.append(Data("\r\n".utf8)) }; part("bundle", "map.bundle", try Data(contentsOf: map)); part("panorama", "image.png", image); body.append(Data("--\(boundary)--\r\n".utf8)); var req = URLRequest(url: base); req.httpMethod = "POST"; req.timeoutInterval = 300; req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type"); let (data, response) = try await URLSession.shared.upload(for: req, from: body); guard let http = response as? HTTPURLResponse, http.statusCode == 200, Self.validOutput(data, original: map) else { status = String(data: data.prefix(1000), encoding: .utf8) ?? "Error de procesamiento"; return }; let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true); let file = dir.appendingPathComponent(map.lastPathComponent); try data.write(to: file, options: .atomic); output = file; status = "Archivo generado. Texturas: \(http.value(forHTTPHeaderField: "X-Replaced") ?? "?")" } catch { status = error.localizedDescription }
 }
}

struct FullDocumentPicker: UIViewControllerRepresentable {
 var types: [UTType] = [.item]
 var completion: (Result<URL, Error>) -> Void
 func makeCoordinator() -> Coordinator { Coordinator(self) }
 func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
  let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
  picker.delegate = context.coordinator
  picker.allowsMultipleSelection = false
  return picker
 }
 func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
 class Coordinator: NSObject, UIDocumentPickerDelegate {
  let parent: FullDocumentPicker
  init(_ parent: FullDocumentPicker) { self.parent = parent }
  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { parent.completion(.failure(CocoaError(.userCancelled))) }
  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
   guard let url = urls.first else { parent.completion(.failure(CocoaError(.fileNoSuchFile))); return }
   let access = url.startAccessingSecurityScopedResource()
   defer { if access { url.stopAccessingSecurityScopedResource() } }
   do {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let copy = dir.appendingPathComponent(url.lastPathComponent)
    try FileManager.default.copyItem(at: url, to: copy)
    parent.completion(.success(copy))
   } catch { parent.completion(.failure(error)) }
  }
 }
}
struct FullPhotoPicker: UIViewControllerRepresentable {
 var completion: (Result<Data, Error>) -> Void
 func makeCoordinator() -> Coordinator { Coordinator(self) }
 func makeUIViewController(context: Context) -> PHPickerViewController {
  var config = PHPickerConfiguration()
  config.filter = .images
  config.selectionLimit = 1
  config.preferredAssetRepresentationMode = .compatible
  let picker = PHPickerViewController(configuration: config)
  picker.delegate = context.coordinator
  return picker
 }
 func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}
 class Coordinator: NSObject, PHPickerViewControllerDelegate {
  let parent: FullPhotoPicker
  init(_ parent: FullPhotoPicker) { self.parent = parent }
  func finish(_ result: Result<Data, Error>) {
   DispatchQueue.main.async { self.parent.completion(result) }
  }
  static func prepareImage(_ data: Data) -> Data? {
   guard let source = CGImageSourceCreateWithData(data as CFData, nil),
    let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, [
     kCGImageSourceCreateThumbnailFromImageAlways: true,
     kCGImageSourceCreateThumbnailWithTransform: true,
     kCGImageSourceThumbnailMaxPixelSize: 4096
    ] as CFDictionary) else { return nil }
   return UIImage(cgImage: cg).pngData()
  }
  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
   guard let provider = results.first?.itemProvider else { finish(.failure(CocoaError(.userCancelled))); return }
   provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, error in
    if let data, let png = Self.prepareImage(data) { self.finish(.success(png)); return }
    provider.loadObject(ofClass: UIImage.self) { object, fallbackError in
     if let ui = object as? UIImage, let raw = ui.jpegData(compressionQuality: 0.95), let png = Self.prepareImage(raw) {
      self.finish(.success(png))
     } else {
      self.finish(.failure(fallbackError ?? error ?? CocoaError(.fileReadCorruptFile)))
     }
    }
   }
  }
 }
}
