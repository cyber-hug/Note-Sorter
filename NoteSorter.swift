import AppKit
import CryptoKit
import ImageIO
import SwiftUI

struct ImageRef: Codable { let index, line: Int }
struct PreviewRequest: Encodable {
  let path, id: String
  let index: Int
}
struct SectionPart {
  let text: String
  let image: ImageRef?
}

func thumbnail(_ bytes: Data, pixels: Int) -> CGImage? {
  guard let src = CGImageSourceCreateWithData(bytes as CFData, nil),
    let type = CGImageSourceGetType(src) as String?,
    [
      "public.png", "public.jpeg", "public.heic", "public.heif", "public.tiff",
      "com.compuserve.gif", "org.webmproject.webp", "com.microsoft.bmp", "public.avif",
      "public.heics",
    ].contains(type)
  else { return nil }
  let options: [CFString: Any] = [
    kCGImageSourceCreateThumbnailFromImageAlways: true,
    kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: pixels,
    kCGImageSourceShouldCacheImmediately: true,
  ]
  return CGImageSourceCreateThumbnailAtIndex(src, 0, options as CFDictionary)
}

final class PreviewModel: ObservableObject {
  @Published var image: CGImage?
  @Published var failed = false
  static let queue: OperationQueue = {
    let queue = OperationQueue()
    queue.maxConcurrentOperationCount = 2
    queue.qualityOfService = .userInitiated
    return queue
  }()
  func load(_ root: URL, _ note: Note, _ ref: ImageRef, _ pixels: Int) {
    guard image == nil && !failed else { return }
    let request = PreviewRequest(path: note.path, id: note.id, index: ref.index)
    Self.queue.addOperation { [weak self] in
      guard self != nil else { return }
      var result: CGImage?
      if let input = try? JSONEncoder().encode(request),
        let data: [Data] = try? run([root.path, "--preview"], input: input)
      {
        for bytes in data {
          if let img = thumbnail(bytes, pixels: pixels) {
            result = img
            break
          }
        }
      }
      let value = result
      DispatchQueue.main.async { [weak self] in
        self?.image = value
        self?.failed = value == nil
      }
    }
  }
}
struct LocalImage: View {
  let root: URL
  let note: Note
  let ref: ImageRef
  let small: Bool
  @StateObject private var model = PreviewModel()
  var body: some View {
    Group {
      if let image = model.image {
        Image(decorative: image, scale: 1).resizable().scaledToFit()
          .accessibilityLabel("Attached image")
      } else if model.failed {
        Label("Image unavailable", systemImage: "photo").foregroundStyle(muted)
      } else {
        ProgressView().controlSize(.small).padding()
      }
    }.frame(maxWidth: .infinity, maxHeight: small ? .infinity : 640, alignment: .center)
      .onAppear { model.load(root, note, ref, small ? 800 : 1600) }
  }
}
struct Note: Codable, Identifiable {
  let id, title, path, body: String
  let media: Int
  var images: [ImageRef]? = nil
  var sections: [SectionPart] {
    guard let refs = images, !refs.isEmpty else { return [SectionPart(text: body, image: nil)] }
    let lines = body.components(separatedBy: "\n")
    var result = [SectionPart]()
    var start = 0
    for ref in refs where ref.line >= start && ref.line < lines.count {
      let text = lines[start..<ref.line].joined(separator: "\n")
      if !text.isEmpty { result.append(SectionPart(text: text, image: nil)) }
      result.append(SectionPart(text: "", image: ref))
      start = ref.line + 1
    }
    if start < lines.count {
      result.append(SectionPart(text: lines[start...].joined(separator: "\n"), image: nil))
    }
    return result
  }
  var preview: String {
    let text = sections.filter { $0.image == nil }.map { $0.text }.joined(separator: "\n")
    if text == title && images?.isEmpty == false { return "" }
    return text.hasPrefix(title + "\n") ? String(text.dropFirst(title.count + 1)) : text
  }
}
struct Scan: Decodable { let notes: [Note], errors: [String] }
struct Receipt: Decodable {
  let done, errors: [String]
  let folder: String
  let missing: Int
}
struct Change: Codable {
  let id: String
  let previous: String?
}
struct History: Codable {
  var marks = [String: String](), undo = [Change](), copied = Set<String>()
}
let demo = [
  (
    "A walk after rain", "Field notes",
    "The rain stopped halfway down the block. Every leaf was holding a little piece of the street upside down.\n\nRecord the sound of the tires on wet pavement before the next storm passes."
  ),
  (
    "Song for a quiet kitchen", "Music",
    "Start with the click of the kettle.\nLeave four beats open.\nDouble the last line in a whisper.\n\nTry it once without the guitar."
  ),
  (
    "Things to plant in May", "Home",
    "• Basil by the back steps\n• Nasturtiums in the blue pot\n• A whole row of snap peas"
  ),
  (
    "The long way home", "Ideas",
    "What would a map look like if the distances were measured in memories?\n\nDraw the route from the library to the river, then ask someone else to draw the same route. Put the two maps over a window."
  ),
].enumerated().map { i, t in
  Note(id: String(i), title: t.0, path: t.1 + "/Practice.html", body: t.2, media: 0)
}
let tabs = ["Unreviewed", "Archive", "Picks", "All", "Later"]
let blue = Color(red: 0.13, green: 0.30, blue: 0.97)
let ink = Color(white: 0.06)
let muted = Color(white: 0.36)
let paper = Color(white: 0.985)
func run<T: Decodable>(_ args: [String], input: Data? = nil) throws -> T {
  let proc = Process()
  let out = Pipe()
  let pipe = Pipe()
  proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
  proc.arguments = ["-I", "-B", Bundle.main.path(forResource: "notes", ofType: "py")!] + args
  proc.standardOutput = out
  proc.standardInput = pipe
  let err = Pipe()
  proc.standardError = err
  try proc.run()
  if let data = input { try pipe.fileHandleForWriting.write(contentsOf: data) }
  pipe.fileHandleForWriting.closeFile()
  let bytes = out.fileHandleForReading.readDataToEndOfFile()
  proc.waitUntilExit()
  if proc.terminationStatus != 0 {
    let msg = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    throw NSError(domain: "Note Sorter", code: 1, userInfo: [NSLocalizedDescriptionKey: msg])
  }
  return try JSONDecoder().decode(T.self, from: bytes)
}
class Deck: ObservableObject {
  @Published var notes = demo
  @Published var history = History()
  @Published var root: URL?
  @Published var tab = 0
  @Published var q = ""
  @Published var cursor = ""
  @Published var busy = ""
  @Published var message = ""
  @Published var full = false
  @Published var shift: CGFloat = 0
  @Published var result: URL?
  var stateFile: URL?
  var picks: [Note] {
    notes.filter { history.marks[$0.id] == "Picks" && !history.copied.contains($0.id) }
  }
  var filtered: [Note] {
    notes.filter { n in
      (tab == 3 || (history.marks[n.id] ?? tabs[0]) == tabs[tab])
        && (q.isEmpty
          || [n.title, n.path, n.body].contains { $0.localizedCaseInsensitiveContains(q) })
    }
  }
  func selectFolder(_ title: String) -> URL? {
    let p = NSOpenPanel()
    p.canChooseDirectories = true
    p.canChooseFiles = false
    p.prompt = title
    return p.runModal() == .OK ? p.url?.resolvingSymlinksInPath() : nil
  }
  func persist() {
    guard let file = stateFile else { return }
    do { try JSONEncoder().encode(history).write(to: file, options: .atomic) } catch {
      message = "Couldn’t save progress. " + error.localizedDescription
    }
  }
  func load() {
    guard let url = selectFolder("Open notes folder") else { return }
    let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
      "Library/Application Support/Leaflet")
    let key = SHA256.hash(data: Data(url.path.utf8)).map { String(format: "%02x", $0) }.joined()
    let file = dir.appendingPathComponent(key + ".json")
    guard !file.resolvingSymlinksInPath().path.hasPrefix(url.path + "/"), url.path != "/" else {
      message = "Select just the exported notes folder."
      return
    }
    busy = "Reading the export…"
    DispatchQueue.global().async {
      do {
        let scan: Scan = try run([url.path])
        guard !scan.notes.isEmpty else {
          DispatchQueue.main.async {
            self.busy = ""
            self.message =
              "No readable HTML or Markdown notes found. Choose the expanded export folder. Skipped \(scan.errors.count) items."
          }
          return
        }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var h = History()
        if FileManager.default.fileExists(atPath: file.path) {
          h = try JSONDecoder().decode(History.self, from: Data(contentsOf: file))
        }
        let saved = h
        DispatchQueue.main.async {
          self.root = url
          self.stateFile = file
          self.notes = scan.notes
          self.history = saved
          self.q = ""
          self.tab = 0
          self.cursor = ""
          self.busy = ""
          if !scan.errors.isEmpty {
            self.message =
              "Skipped \(scan.errors.count) unreadable items.\n"
              + scan.errors.prefix(4).joined(separator: "\n")
          }
        }
      } catch {
        DispatchQueue.main.async {
          self.busy = ""
          self.message = error.localizedDescription
        }
      }
    }
  }
  func mark(_ n: Note, _ value: String, _ list: [Note]) {
    guard busy.isEmpty else { return }
    let index = list.firstIndex { $0.id == n.id } ?? 0
    cursor = list[(index + 1) % list.count].id
    if history.marks[n.id] != value {
      history.undo.append(Change(id: n.id, previous: history.marks[n.id]))
      history.marks[n.id] = value
      persist()
    }
  }
  func undo() {
    guard let c = history.undo.popLast() else { return }
    history.marks[c.id] = c.previous
    tab = tabs.firstIndex(of: c.previous ?? tabs[0]) ?? 0
    q = ""
    cursor = c.id
    persist()
    if !notes.contains(where: { $0.id == c.id }) {
      message = "That note has changed or is absent from this export."
    }
  }
  func export() {
    let pending = picks
    guard let root = root, !pending.isEmpty, let dest = selectFolder("Choose vault folder") else {
      return
    }
    let confirm = NSAlert()
    confirm.messageText = "Copy \(pending.count) picks to \(dest.lastPathComponent)?"
    confirm.informativeText =
      "All uncopied picks, including any hidden by search, will go into a new subfolder in \(dest.path). Choose a local, unsynced folder for privacy. Undo changes decisions only.\n\nHTML becomes Markdown with supported local media. Markdown files are copied unchanged. Their linked files are not bundled."
    confirm.addButton(withTitle: "Copy picks")
    confirm.addButton(withTitle: "Cancel")
    guard confirm.runModal() == .alertFirstButtonReturn else { return }
    busy = "Copying picks…"
    DispatchQueue.global().async {
      do {
        let data = try JSONEncoder().encode(pending.map { ["id": $0.id, "path": $0.path] })
        let r: Receipt = try run([root.path, dest.path], input: data)
        DispatchQueue.main.async {
          self.busy = ""
          self.history.copied.formUnion(r.done)
          self.result = URL(fileURLWithPath: r.folder)
          self.message =
            "Copied \(r.done.count) notes. Skipped \(r.errors.count) changed or unreadable notes. \(r.missing) media references left as placeholders.\n"
            + r.errors.prefix(3).joined(separator: "\n")
          self.persist()
        }
      } catch {
        DispatchQueue.main.async {
          self.busy = ""
          self.message = error.localizedDescription
        }
      }
    }
  }
}

struct Pill: ButtonStyle {
  var solid = false
  @Environment(\.isEnabled) var enabled
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: 13, weight: .semibold)).padding(.horizontal, 15).frame(
      height: 36
    )
    .foregroundStyle(solid && enabled ? Color.white : ink)
    .background(solid && enabled ? ink : Color.black.opacity(0.055), in: Capsule())
    .opacity(enabled ? (configuration.isPressed ? 0.55 : 1) : 0.42)
  }
}

// All marks use a 32 point grid.
struct Glyph: Shape {
  let kind: Int
  func path(in rect: CGRect) -> Path {
    var p = Path()
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
      CGPoint(x: rect.minX + x * rect.width / 32, y: rect.minY + y * rect.height / 32)
    }
    switch kind {
    case 1:
      p.move(to: pt(6, 6))
      p.addLine(to: pt(26, 26))
      p.move(to: pt(6, 26))
      p.addLine(to: pt(26, 6))
    case 2:
      p.move(to: pt(16, 28))
      p.addCurve(to: pt(2, 12), control1: pt(13, 26), control2: pt(2, 19))
      p.addCurve(to: pt(16, 7), control1: pt(2, 4), control2: pt(11, 1))
      p.addCurve(to: pt(30, 12), control1: pt(21, 1), control2: pt(30, 4))
      p.addCurve(to: pt(16, 28), control1: pt(30, 19), control2: pt(19, 26))
      p.closeSubpath()
    case 4:
      p.move(to: pt(9, 10))
      p.addCurve(to: pt(23, 10), control1: pt(10, 2), control2: pt(23, 2))
      p.addCurve(to: pt(16, 20), control1: pt(23, 15.5), control2: pt(16, 15))
      p.move(to: pt(16, 27))
      p.addLine(to: pt(16, 27.5))
    default:
      p.move(to: pt(1, 27))
      p.addLine(to: pt(1, 17))
      p.addQuadCurve(to: pt(19, 2), control: pt(1, 2))
      p.addLine(to: pt(26, 2))
      p.closeSubpath()
      p.move(to: pt(6, 30))
      p.addLine(to: pt(31, 5))
      p.addLine(to: pt(31, 15))
      p.addQuadCurve(to: pt(13, 30), control: pt(31, 30))
      p.closeSubpath()
    }
    return p
  }
}
struct Browser: View {
  @StateObject var d = Deck()
  @FocusState var searching: Bool
  var later: Int { d.notes.filter { d.history.marks[$0.id] == "Later" }.count }
  func select(_ tab: Int) {
    d.tab = tab
    d.cursor = ""
    searching = false
  }
  var top: some View {
    HStack(spacing: 12) {
      Glyph(kind: 0).fill(blue).frame(width: 32, height: 32)
      Text("Note Sorter").font(.system(size: 26, weight: .bold)).tracking(-1)
      Text(d.root?.lastPathComponent ?? "Practice deck").lineLimit(1).foregroundStyle(muted)
      Spacer()
      Button {
        d.load()
      } label: {
        Label("Open folder", systemImage: "folder")
      }.buttonStyle(Pill())
      Button {
        d.export()
      } label: {
        Label("Copy picks (\(d.picks.count))", systemImage: "square.on.square")
      }.buttonStyle(Pill(solid: true)).disabled(d.picks.isEmpty || d.root == nil)
    }
  }
  var filters: some View {
    HStack(spacing: 5) {
      ForEach([0, 4, 2, 1, 3], id: \.self) { i in
        Button(i == 4 && later > 0 ? "Later  \(later)" : tabs[i]) { select(i) }
          .buttonStyle(.plain).font(.system(size: 14, weight: .semibold))
          .padding(.horizontal, 10).frame(height: 35).foregroundStyle(d.tab == i ? blue : muted)
          .background(d.tab == i ? blue.opacity(0.085) : Color.clear, in: Capsule())
      }
      Spacer()
      HStack {
        Image(systemName: "magnifyingglass")
        TextField("Search this deck", text: $d.q).textFieldStyle(.plain).focused($searching)
          .onSubmit { searching = false }
        if !d.q.isEmpty {
          Button {
            d.q = ""
            searching = false
          } label: {
            Image(systemName: "xmark.circle.fill")
          }.buttonStyle(.plain)
        }
      }.padding(.horizontal, 13).frame(maxWidth: 218, minHeight: 35).background(
        Color.black.opacity(0.045), in: Capsule())
    }
  }
  var body: some View {
    let list = d.filtered
    let index = list.firstIndex { $0.id == d.cursor } ?? 0
    VStack(spacing: 20) {
      top
      filters
      if !list.isEmpty {
        let n = list[index]
        VStack(spacing: 12) {
          HStack {
            Text("\(index+1) of \(list.count)").monospacedDigit()
            Spacer()
            undo
          }.foregroundStyle(muted).font(.system(size: 13, weight: .medium)).padding(.horizontal, 6)
          card(n, index, list)
        }.frame(maxWidth: 618)
          .overlay(alignment: .leading) { arrow(-1, index, list).offset(x: -54) }
          .overlay(alignment: .trailing) { arrow(1, index, list).offset(x: 54) }
        HStack(spacing: 44) {
          choice(1, "Archive", n, list)
          choice(4, "Later", n, list)
          choice(2, "Pick", n, list)
        }.padding(.top, 6)
          .background {
            if !searching && !d.full {
              Group {
                Button("") { decide(n, 1, list) }.keyboardShortcut(.leftArrow, modifiers: [])
                Button("") { decide(n, 2, list) }.keyboardShortcut(.rightArrow, modifiers: [])
                Button("") { decide(n, 4, list) }.keyboardShortcut("/", modifiers: .shift)
                Button("") { d.full = true }.keyboardShortcut(.space, modifiers: [])
              }.hidden()
            }
          }
          .sheet(isPresented: $d.full) { reader(n) }
      } else {
        Spacer()
        Text(!d.q.isEmpty ? "No matches here" : d.tab == 0 ? "All caught up" : "Nothing here yet")
          .font(.title.bold())
        HStack {
          undo
          if d.q.isEmpty && d.tab == 0 && later > 0 {
            Button("Revisit \(later) in Later") { select(4) }.buttonStyle(Pill(solid: true))
          } else {
            Button("Show all notes") {
              d.q = ""
              select(3)
            }.buttonStyle(Pill())
          }
        }
        Spacer()
      }
    }.padding(.horizontal, 32).padding(.vertical, 24).frame(
      minWidth: 800, idealWidth: 910, minHeight: 630, idealHeight: 740
    )
    .foregroundStyle(ink).background(paper).preferredColorScheme(.light).tint(blue)
    .onChange(of: d.q) { _, _ in d.cursor = "" }
    .disabled(!d.busy.isEmpty)
    .overlay {
      if !d.busy.isEmpty {
        VStack {
          ProgressView()
          Text(d.busy)
        }.padding(30).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
      }
    }
    .alert(
      "Note Sorter",
      isPresented: Binding(get: { !d.message.isEmpty }, set: { if !$0 { d.message = "" } })
    ) {
      if let url = d.result {
        Button("Show folder") {
          NSWorkspace.shared.open(url)
          d.result = nil
        }
      }
      Button("OK") { d.result = nil }
    } message: {
      Text(d.message)
    }
  }
  var undo: some View {
    Button {
      d.undo()
    } label: {
      Label("Undo", systemImage: "arrow.uturn.backward")
    }.buttonStyle(Pill()).disabled(d.history.undo.isEmpty).keyboardShortcut("z")
  }
  func decide(_ n: Note, _ value: Int, _ list: [Note]) {
    searching = false
    d.mark(n, tabs[value], list)
  }
  func arrow(_ delta: Int, _ i: Int, _ list: [Note]) -> some View {
    Button {
      searching = false
      d.cursor = list[(i + delta + list.count) % list.count].id
    } label: {
      Image(systemName: delta < 0 ? "chevron.left" : "chevron.right").font(.title3).padding(12)
    }.buttonStyle(.plain).disabled(list.count < 2).help("Browse without deciding")
  }
  func choice(_ kind: Int, _ label: String, _ n: Note, _ list: [Note]) -> some View {
    let heart = kind == 2
    return Button {
      decide(n, kind, list)
    } label: {
      VStack(spacing: 7) {
        ZStack {
          Circle().fill(heart ? blue : .white)
          Circle().stroke(heart ? blue : ink.opacity(0.16), lineWidth: 1)
          if heart {
            Glyph(kind: kind).fill(.white).frame(width: 28, height: 28)
          } else {
            Glyph(kind: kind).stroke(ink, style: StrokeStyle(lineWidth: 3, lineCap: .round)).frame(
              width: 27, height: 27)
          }
        }.frame(width: 62, height: 62)
        Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(heart ? blue : ink)
      }.contentShape(Rectangle())
    }.buttonStyle(.plain)
      .help(
        kind == 1
          ? "Leave in the archive" : heart ? "Flag for Obsidian" : "Come back to this note later")
  }
  func card(_ n: Note, _ i: Int, _ list: [Note]) -> some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text(n.path).lineLimit(1).truncationMode(.middle)
        Spacer()
        if n.media > 0 { Label("\(n.media)", systemImage: "paperclip") }
        if d.history.copied.contains(n.id) { Text("Copied") }
        if d.tab == 3 { Text(d.history.marks[n.id] ?? tabs[0]) }
        Image(systemName: "arrow.up.left.and.arrow.down.right").foregroundStyle(blue)
      }.foregroundStyle(muted).font(.system(size: 13, weight: .medium))
      Text(n.title).font(.system(size: 32, weight: .bold)).tracking(-0.9).lineLimit(2)
      HStack(alignment: .top, spacing: 16) {
        if let root = d.root, let ref = n.images?.first {
          LocalImage(root: root, note: n, ref: ref, small: true).id(root.path + n.id)
            .frame(maxWidth: n.preview.isEmpty ? .infinity : 190, maxHeight: .infinity)
            .background(ink.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        if !n.preview.isEmpty {
          Text(verbatim: String(n.preview.prefix(1800))).font(.system(size: 19)).lineSpacing(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).clipped()
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).clipped()
    }.padding(34).background(.white, in: RoundedRectangle(cornerRadius: 24))
      .overlay { RoundedRectangle(cornerRadius: 24).stroke(ink.opacity(0.12)) }
      .shadow(color: .black.opacity(0.055), radius: 14, y: 6)
      .overlay {
        if abs(d.shift) > 25 {
          Text(d.shift > 0 ? "Pick" : "Archive").font(.title2.bold()).padding().foregroundStyle(
            .white
          ).background(d.shift > 0 ? blue : ink, in: Capsule()).allowsHitTesting(false)
        }
      }
      .rotationEffect(.degrees(Double(d.shift) / 36)).offset(x: d.shift)
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
          .onChanged { v in d.shift = v.translation.width }
          .onEnded { v in
            let x = v.translation.width
            withAnimation(.spring(duration: 0.22)) { d.shift = 0 }
            if abs(x) > 85 {
              decide(n, x > 0 ? 2 : 1, list)
            } else if abs(x) < 8 && abs(v.translation.height) < 8 {
              searching = false
              d.full = true
            }
          }
      )
      .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
      .accessibilityAction { d.full = true }
  }
  func reader(_ n: Note) -> some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        Text(n.path).foregroundStyle(muted).lineLimit(2)
        Spacer()
        Button("Done") { d.full = false }.keyboardShortcut(.cancelAction)
      }
      Divider()
      ScrollView {
        let parts = n.sections
        LazyVStack(alignment: .leading, spacing: 18) {
          Text(n.title).font(.system(size: 30, weight: .bold))
          ForEach(parts.indices, id: \.self) { i in
            if let ref = parts[i].image, let root = d.root {
              LocalImage(root: root, note: n, ref: ref, small: false).id(
                n.id + ":" + String(ref.index))
            } else {
              let raw = parts[i].text
              let text =
                i == 0 && (raw == n.title || raw.hasPrefix(n.title + "\n"))
                ? String(raw.dropFirst(n.title.count + 1)) : raw
              if !text.isEmpty {
                Text(verbatim: text).font(.system(size: 17)).lineSpacing(6).textSelection(
                  .enabled)
              }
            }
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }
    }.padding(28).frame(minWidth: 600, idealWidth: 680, minHeight: 420, idealHeight: 540)
      .background(paper)
  }
}
@main struct NoteSorter: App {
  var body: some Scene {
    Window("Note Sorter", id: "main") { Browser() }.windowResizability(.contentMinSize)
  }
}
