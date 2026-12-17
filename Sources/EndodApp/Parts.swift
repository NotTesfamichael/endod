import EndodCore
import SwiftUI

/// The colored header of a page, with its living scene.
struct Band: View {
  @Environment(Model.self) private var model
  let page: Page
  let title: String
  let text: String
  let space: Namespace.ID
  var body: some View {
    ZStack(alignment: .leading) {
      LiveScene(page: page, facts: model.facts(page)).containerRelativeFrame(.horizontal, alignment: .trailing) { w, _ in w * 0.42 }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.4)], startPoint: .leading, endPoint: .trailing))
        .frame(maxWidth: .infinity, alignment: .trailing)
      VStack(alignment: .leading, spacing: 8) {
        Text(title).font(.system(size: 27, weight: .bold)).tracking(-0.4).contentTransition(.numericText())
        Text(text).font(.system(size: 13)).opacity(0.94).fixedSize(horizontal: false, vertical: true)
      }
      .containerRelativeFrame(.horizontal, alignment: .leading) { w, _ in w * 0.48 }.padding(.leading, 28)
    }
    .foregroundStyle(.white).frame(height: 156)
    .background { Glow(hue: page.hue).matchedGeometryEffect(id: page, in: space) }
    .clipShape(.rect(cornerRadius: 26, style: .continuous))
    .shadow(color: oklch(0.45, 0.18, page.hue, 0.35), radius: 14, y: 10)
  }
}

struct Glow: View {
  let hue: Double
  var body: some View {
    GeometryReader { g in
      LinearGradient(colors: [oklch(0.55, 0.19, hue), oklch(0.37, 0.14, hue)], startPoint: UnitPoint(x: 0.4, y: 0), endPoint: UnitPoint(x: 0.6, y: 1))
        .overlay { RadialGradient(colors: [oklch(0.74, 0.15, hue), oklch(0.74, 0.15, hue, 0)], center: UnitPoint(x: 0.88, y: 0), startRadius: 0, endRadius: max(g.size.width, g.size.height) * 0.6) }
    }
  }
}

/// Rows in one white card. Only the rows on screen are built.
struct Rows<Data: RandomAccessCollection, Row: View, Head: View>: View where Data.Element: Identifiable {
  @Environment(\.theme) private var theme
  let data: Data
  @ViewBuilder var head: Head
  @ViewBuilder let row: (Data.Element) -> Row
  var body: some View {
    LazyVStack(spacing: 0) {
      head
      ForEach(data) { item in
        row(item)
        if item.id != data.last?.id { theme.line.frame(height: 1).padding(.horizontal, 14) }
      }
    }
    .clipShape(.rect(cornerRadius: 20, style: .continuous)).card()
  }
}

struct ItemRow: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let item: Item
  var showTag = true
  @State private var over = false
  var body: some View {
    let open = model.info == .item(item.id), on = model.selected.contains(item.id)
    HStack(spacing: 12) {
      Button { model.toggle(item) } label: { Check(on: on && item.selectable, off: !item.selectable).padding(6).contentShape(.rect) }
        .buttonStyle(Plain()).padding(-6).accessibilityLabel("Select \(item.name)").accessibilityAddTraits(on ? .isSelected : [])
      if item.section == .apps, item.group != "left" { AppIcon(path: item.paths.first ?? "") }
      VStack(alignment: .leading, spacing: 1) {
        Text(item.name).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle)
        if !item.detail.isEmpty { Text(item.detail).font(.system(size: 11)).foregroundStyle(theme.dim).lineLimit(1).truncationMode(.middle) }
      }
      .frame(maxWidth: .infinity, alignment: .leading).help(item.name)
      if showTag { Text(item.locked ?? item.tag).font(.system(size: 12)).foregroundStyle(item.caution || item.locked == "Needs access" || item.locked == "No lockfile" ? theme.warn : theme.dim).lineLimit(1).minimumScaleFactor(0.85).frame(width: 112, alignment: .trailing) }
      Text(item.tag == "Size unknown" ? "?" : size(model.chosen(item).bytes)).font(.system(size: 13, weight: .semibold)).monospacedDigit().lineLimit(1).frame(width: 62, alignment: .trailing)
      Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.dim).offset(x: over ? 2 : 0)
    }
    .padding(.horizontal, 14).frame(height: item.detail.isEmpty ? 38 : 48)
    .background(open ? theme.accent.opacity(0.13) : over ? theme.well.opacity(0.7) : .clear)
    .contentShape(.rect).pointer(.hand).onTapGesture { model.show(.item(item.id)) }
    .onHover { over = $0 }.animation(.easeOut(duration: 0.15), value: over)
    .accessibilityElement(children: .combine).accessibilityAction(named: "Details") { model.show(.item(item.id)) }
  }
}

struct AppIcon: View {
  let path: String
  var side: CGFloat = 28
  @State private var image: NSImage?
  var body: some View {
    ZStack { if let image { Image(nsImage: image).resizable() } }.frame(width: side, height: side)
      .task(id: path) { let p = path; image = await Task.detached { NSWorkspace.shared.icon(forFile: p) }.value }
      .accessibilityHidden(true)
  }
}

/// The first line of a list: select all, and the total.
struct SelectAll: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let items: [Item]
  var note = ""
  var body: some View {
    let can = items.filter(\.selectable), on = can.filter { model.selected.contains($0.id) }
    if !can.isEmpty {
      Button {
        if on.count == can.count { model.selected.subtract(can.map(\.id)) } else { model.selected.formUnion(can.map(\.id)) }
        model.summarize()
      } label: {
        HStack(spacing: 12) {
          Check(on: on.count == can.count, mixed: !on.isEmpty && on.count < can.count)
          Text(on.isEmpty ? "Select all \(can.count)" : "\(on.count) of \(can.count) selected").contentTransition(.numericText())
          Spacer()
          Text(note)
          Text(size(model.bytes(can))).monospacedDigit().padding(.trailing, 22)
        }
        .font(.system(size: 12)).foregroundStyle(theme.dim).padding(.horizontal, 14).frame(height: 38).contentShape(.rect)
      }
      .buttonStyle(Plain())
      theme.line.frame(height: 1).padding(.horizontal, 14)
    }
  }
}

struct SwitchRow: View {
  @Environment(Model.self) private var model
  @Environment(\.theme) private var theme
  let name: String
  var detail = ""
  var tag = ""
  var warn = false
  let info: Model.Info
  let on: Bool
  let set: (Bool) -> Void
  @State private var over = false
  var body: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 1) {
        Text(name).font(.system(size: 13, weight: .medium))
        if !detail.isEmpty { Text(detail).font(.system(size: 11.5)).foregroundStyle(theme.dim).fixedSize(horizontal: false, vertical: true) }
      }
      Spacer(minLength: 8)
      if !tag.isEmpty { Text(tag).font(.system(size: 12)).fixedSize().foregroundStyle(warn ? theme.warn : theme.dim) }
      Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(theme.dim).offset(x: over ? 2 : 0)
      Toggle(name, isOn: Binding(get: { on }, set: set)).toggleStyle(Switch()).labelsHidden()
    }
    .padding(.horizontal, 14).padding(.vertical, 9).frame(minHeight: 44)
    .background(model.info == info ? theme.accent.opacity(0.13) : over ? theme.well.opacity(0.7) : .clear)
    .contentShape(.rect).pointer(.hand).onTapGesture { model.show(info) }.onHover { over = $0 }.animation(.easeOut(duration: 0.15), value: over)
  }
}

struct Tabs: View {
  @Environment(\.theme) private var theme
  let options: [(String, String, String)]
  let current: String
  let pick: (String) -> Void
  @Namespace private var space
  var body: some View {
    HStack(spacing: 2) {
      ForEach(options, id: \.0) { id, name, note in
        Button { withAnimation(.bouncy) { pick(id) } } label: {
          HStack(spacing: 6) { Text(name).fontWeight(id == current ? .semibold : .regular); Text(note).font(.system(size: 11)).foregroundStyle(theme.dim).monospacedDigit() }
            .padding(.horizontal, 13).frame(height: 30)
            .background { if id == current { Capsule().fill(theme.card).shadow(color: theme.shadow, radius: 4, y: 2).matchedGeometryEffect(id: "tab", in: space) } }
            .contentShape(.capsule)
        }.buttonStyle(Plain()).accessibilityAddTraits(id == current ? .isSelected : [])
      }
    }
    .padding(3).background(theme.up, in: .capsule)
  }
}

/// The list of groups on the left of Caches and Tweaks.
struct GroupList: View {
  @Environment(\.theme) private var theme
  let options: [(id: String, name: String, value: String, note: String)]
  let current: String
  let pick: (String) -> Void
  @Namespace private var space
  var body: some View {
    VStack(spacing: 2) {
      ForEach(options, id: \.id) { o in
        Button { withAnimation(.bouncy) { pick(o.id) } } label: {
          HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
              Text(o.name).font(.system(size: 13, weight: o.id == current ? .semibold : .regular))
              if !o.note.isEmpty { Text(o.note).font(.system(size: 11)).foregroundStyle(theme.dim) }
            }
            Spacer()
            Text(o.value).font(.system(size: 12)).monospacedDigit()
          }
          .padding(.horizontal, 13).padding(.vertical, 8)
          .background { if o.id == current { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.card).shadow(color: theme.shadow, radius: 6, y: 3).matchedGeometryEffect(id: "group", in: space) } }
          .contentShape(.rect)
        }.buttonStyle(Plain())
      }
    }.frame(width: 190)
  }
}

struct Note<Action: View>: View {
  @Environment(\.theme) private var theme
  var title = ""
  let text: String
  @ViewBuilder var action: Action
  var body: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 3) {
        if !title.isEmpty { Text(title).font(.system(size: 13, weight: .semibold)) }
        Text(text).font(.system(size: 12)).foregroundStyle(theme.dim).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
      action
    }.padding(16).card()
  }
}

struct Empty<Action: View>: View {
  @Environment(\.theme) private var theme
  let title: String
  let text: String
  var busy = false
  @ViewBuilder var action: Action
  var body: some View {
    VStack(spacing: 8) {
      if busy { ProgressView().controlSize(.small) }
      Text(title).font(.system(size: 16, weight: .semibold))
      Text(text).foregroundStyle(theme.dim).multilineTextAlignment(.center).frame(maxWidth: 380)
      action.padding(.top, 6)
    }.frame(maxWidth: .infinity).padding(.vertical, 44).card()
  }
}

struct Bars: View {
  @Environment(\.theme) private var theme
  let parts: [Part]
  @State private var grown = false
  var body: some View {
    let most = Double(max(1, parts.map(\.bytes).max() ?? 1))
    VStack(spacing: 9) {
      ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
        VStack(spacing: 4) {
          HStack { Text(p.name).lineLimit(1).truncationMode(.middle).help(p.name); Spacer(minLength: 8); Text(size(p.bytes)).monospacedDigit().foregroundStyle(theme.dim) }.font(.system(size: 12))
          GeometryReader { g in
            Capsule().fill(theme.well).overlay(alignment: .leading) { Capsule().fill(theme.accent).frame(width: grown ? max(4, g.size.width * Double(p.bytes) / most) : 0) }
          }.frame(height: 5)
        }
      }
    }.onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.85)) { grown = true } }
  }
}

struct Facts2: View {
  @Environment(\.theme) private var theme
  let rows: [(String, String)]
  var stacked = false
  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(rows.enumerated()), id: \.offset) { i, r in
        if i > 0 { theme.line.frame(height: 1) }
        Group {
          if stacked { VStack(alignment: .leading, spacing: 1) { Text(r.0).fixedSize(horizontal: false, vertical: true); Text(r.1).foregroundStyle(theme.dim).font(.system(size: 11)) }.frame(maxWidth: .infinity, alignment: .leading) }
          else { HStack(alignment: .top) { Text(r.0).foregroundStyle(theme.dim); Spacer(minLength: 10); Text(r.1).multilineTextAlignment(.trailing) } }
        }.font(.system(size: 12)).textSelection(.enabled).pointer(.text).padding(.vertical, 8)
      }
    }.padding(.horizontal, 12).background(theme.well, in: .rect(cornerRadius: 13, style: .continuous))
  }
}

struct Code: View {
  @Environment(\.theme) private var theme
  let lines: [String]
  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
        Text(line).font(.system(size: 12)).textSelection(.enabled).pointer(.text).fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 11).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
          .foregroundStyle(.white).background(oklch(0.21, 0.02, theme.hue), in: .rect(cornerRadius: 10, style: .continuous))
      }
    }
  }
}
