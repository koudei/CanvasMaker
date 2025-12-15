//
//  ContentView.swift
//  CanvasMaker
//
//  Created by 西室凱 on 2025/12/08.
//
import SwiftUI

// MARK: - Data Models

struct EditorPoint: Identifiable, Equatable {
    let id = UUID()
    var location: CGPoint
}

struct Layer: Identifiable, Equatable {
    let id = UUID()
    var name: String
    var points: [EditorPoint] = []
    
    // 表示・操作設定
    var isVisible: Bool = true
    var isLocked: Bool = false
    
    // パス・描画設定
    var color: Color = .blue
    var closePath: Bool = true
    var useRoundedCorners: Bool = false
    var cornerRadius: CGFloat = 20.0
}

// MARK: - Main View

struct ContentView: View {
    // MARK: - State
    
    // キャンバス設定
    @State private var canvasSize: CGSize = CGSize(width: 300, height: 300)
    
    // レイヤー管理
    @State private var layers: [Layer] = [
        Layer(name: "Layer 1")
    ]
    @State private var activeLayerId: UUID? // 現在編集中のレイヤーID
    
    // 選択・編集状態
    @State private var selection: UUID? // 選択中の点のID
    @State private var snapLines: (x: CGFloat?, y: CGFloat?) = (nil, nil)
    @FocusState private var isFocused: Bool

    // 履歴 (レイヤー全体の配列を保存)
    @State private var undoStack: [[Layer]] = []
    @State private var redoStack: [[Layer]] = []
    
    // ドラッグ状態
    @State private var isDraggingPoint = false
    @State private var dragStartSnapshot: [Layer]? = nil // ドラッグ開始時の全レイヤー状態
    @State private var coordEditSnapshotTaken = false
    
    // 設定定数
    let snapThreshold: CGFloat = 10.0

    // ヘルパー: 現在のアクティブレイヤーへのBinding（安全に取り出す用）
    private var activeLayerBinding: Binding<Layer>? {
        guard let id = activeLayerId,
              let index = layers.firstIndex(where: { $0.id == id }) else { return nil }
        return $layers[index]
    }
    
    // ヘルパー: 現在のアクティブレイヤー（読み取り専用）
    private var activeLayer: Layer? {
        guard let id = activeLayerId else { return nil }
        return layers.first(where: { $0.id == id })
    }

    var body: some View {
        HStack(spacing: 0) {
            // 左側：キャンバスエリア
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                    .onTapGesture { selection = nil }
               
                // 実際の描画エリア
                ZStack {
                    // 0. 背景
                    Color.white
                        .opacity(0.8)
                        .shadow(radius: 5)
                        .onTapGesture { location in
                            // ロックされていないアクティブレイヤーがある場合のみ点を追加
                            if let layer = activeLayer, !layer.isLocked {
                                addPoint(at: location)
                            }
                        }

                    // 1. グリッド
                    GridBackground(interval: 50, size: canvasSize)
                        .allowsHitTesting(false)
                    
                    // 2. レイヤー描画（下から順に）
                    Canvas { context, size in
                        // 表示がONのレイヤーを全て描画
                        for layer in layers where layer.isVisible {
                            drawLayerPath(context: context, layer: layer)
                        }
                    }
                    .allowsHitTesting(false)

                    // 3. スナップガイド
                    Canvas { context, size in
                        if let x = snapLines.x {
                            var path = Path()
                            path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(path, with: .color(.red), style: StrokeStyle(lineWidth: 1, dash: [5]))
                        }
                        if let y = snapLines.y {
                            var path = Path()
                            path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
                            context.stroke(path, with: .color(.red), style: StrokeStyle(lineWidth: 1, dash: [5]))
                        }
                    }
                    .allowsHitTesting(false)

                    // 4. 操作ハンドル（アクティブレイヤーのみ表示・操作可能）
                    if let layer = activeLayer, layer.isVisible {
                        ForEach(layer.points) { point in
                            HandleView(point: point, color: layer.color, isSelected: selection == point.id)
                                .position(point.location)
                                .opacity(layer.isLocked ? 0.5 : 1.0) // ロック時は半透明
                                .highPriorityGesture(
                                    // ロック時はドラッグ無効
                                    layer.isLocked ? nil :
                                    DragGesture(coordinateSpace: .named("CanvasSpace"))
                                        .onChanged { value in
                                            if !isDraggingPoint {
                                                dragStartSnapshot = layers // 現在の全レイヤー状態を保存
                                                isDraggingPoint = true
                                            }
                                            selectPoint(id: point.id)
                                            let cx = min(max(value.location.x, 0), canvasSize.width)
                                            let cy = min(max(value.location.y, 0), canvasSize.height)
                                            updatePointPosition(id: point.id, newLocation: CGPoint(x: cx, y: cy))
                                        }
                                        .onEnded { _ in
                                            snapLines = (nil, nil)
                                            if isDraggingPoint {
                                                if let snap = dragStartSnapshot { pushUndoSnapshot(snap) }
                                                dragStartSnapshot = nil; isDraggingPoint = false
                                            }
                                        }
                                )
                                .onTapGesture {
                                    if !layer.isLocked {
                                        selectPoint(id: point.id)
                                    }
                                }
                        }
                    }
                }
                .frame(width: canvasSize.width, height: canvasSize.height)
                .coordinateSpace(name: "CanvasSpace")
                .clipShape(Rectangle())
                .overlay(Rectangle().stroke(Color.gray, lineWidth: 1))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .focusable()
            .focused($isFocused)
            // キーボード操作系（アクティブレイヤーかつ非ロック時のみ有効にするガードを入れる）
            .onKeyPress(.leftArrow)  { if isEditable { moveSelection(x: -1, y: 0); return .handled }; return .ignored }
            .onKeyPress(.rightArrow) { if isEditable { moveSelection(x: 1, y: 0); return .handled }; return .ignored }
            .onKeyPress(.upArrow)    { if isEditable { moveSelection(x: 0, y: -1); return .handled }; return .ignored }
            .onKeyPress(.downArrow)  { if isEditable { moveSelection(x: 0, y: 1); return .handled }; return .ignored }
            .onKeyPress(.delete)     { if isEditable { deleteSelection(); return .handled }; return .ignored }
            .onAppear {
                isFocused = true
                // 初期レイヤーを選択状態に
                if activeLayerId == nil, let first = layers.first {
                    activeLayerId = first.id
                }
            }

            // 右側：コントロールパネル
            VStack(alignment: .leading, spacing: 0) {
                Text("Shape Path Builder")
                    .font(.headline).padding()
                Divider()
               
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                       
                        // 1. Canvas Size
                        Group {
                            Text("Canvas Size").font(.subheadline).bold()
                            HStack {
                                Label("W", systemImage: "arrow.left.and.right").labelStyle(.titleOnly).font(.caption)
                                TextField("Width", value: Binding(
                                    get: { Double(canvasSize.width) }, set: { canvasSize.width = CGFloat($0) }
                                ), format: .number).textFieldStyle(.roundedBorder)
                                Label("H", systemImage: "arrow.up.and.down").labelStyle(.titleOnly).font(.caption)
                                TextField("Height", value: Binding(
                                    get: { Double(canvasSize.height) }, set: { canvasSize.height = CGFloat($0) }
                                ), format: .number).textFieldStyle(.roundedBorder)
                            }
                        }
                        Divider()

                        // MARK: - Layer Management
                        Group {
                            HStack {
                                Text("Layers").font(.subheadline).bold()
                                Spacer()
                                Button(action: addLayer) {
                                    Image(systemName: "plus")
                                }
                            }
                            
                            // 上にあるレイヤーをリストの上に出すためにreversed
                            ForEach($layers.reversed()) { $layer in
                                HStack {
                                    // [NEW] 選択スイッチ (ラジオボタン風)
                                    Button(action: {
                                        activeLayerId = layer.id
                                        selection = nil // レイヤー切り替え時に点の選択を解除
                                    }) {
                                        Image(systemName: activeLayerId == layer.id ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(activeLayerId == layer.id ? .blue : .gray.opacity(0.5))
                                            .font(.system(size: 16))
                                    }
                                    .buttonStyle(.plain) // 行全体のクリック判定と干渉しないようにする
                                    .padding(.trailing, 4)

                                    // 可視切り替え
                                    Button(action: { layer.isVisible.toggle() }) {
                                        Image(systemName: layer.isVisible ? "eye" : "eye.slash")
                                            .foregroundColor(layer.isVisible ? .primary : .gray)
                                            .frame(width: 20) // 幅を固定してアイコン位置を揃える
                                    }.buttonStyle(.plain)
                                    
                                    // ロック切り替え
                                    Button(action: { layer.isLocked.toggle() }) {
                                        Image(systemName: layer.isLocked ? "lock.fill" : "lock.open")
                                            .foregroundColor(layer.isLocked ? .orange : .gray)
                                            .font(.caption)
                                            .frame(width: 20)
                                    }.buttonStyle(.plain)

                                    // レイヤー名（タップでも選択可能のまま維持）
                                    TextField("Name", text: $layer.name)
                                        .textFieldStyle(.plain)
                                        .padding(4)
                                        .background(activeLayerId == layer.id ? Color.blue.opacity(0.1) : Color.clear)
                                        .cornerRadius(4)
                                        .onTapGesture {
                                            activeLayerId = layer.id
                                            selection = nil
                                        }
                                    
                                    Spacer()
                                    
                                    // 削除ボタン
                                    if layers.count > 1 {
                                        Button(action: { deleteLayer(id: layer.id) }) {
                                            Image(systemName: "trash")
                                                .foregroundColor(.red)
                                                .font(.caption)
                                        }.buttonStyle(.plain)
                                    }
                                }
                                .padding(.vertical, 4) // 少し余白を広げて押しやすく
                                .padding(.horizontal, 4)
                                .background(activeLayerId == layer.id ? Color.blue.opacity(0.05) : Color.clear) // 選択行を薄くハイライト
                                .cornerRadius(6)
                            }
                        }

                        Divider()

                        // MARK: - Active Layer Settings
                        if let binding = activeLayerBinding {
                            Text("Active Layer: \(binding.wrappedValue.name)").font(.subheadline).bold()
                            
                            // Point Info
                            Group {
                                Text("Points: \(binding.wrappedValue.points.count)").font(.caption).foregroundColor(.secondary)
                                
                                if let sel = selection, let p = binding.wrappedValue.points.first(where: { $0.id == sel }) {
                                    Text(String(format: "Selected: (%.1f, %.1f)", p.location.x, p.location.y))
                                        .font(.caption).monospacedDigit()
                                    HStack {
                                        Text("X")
                                        TextField("X", value: Binding(
                                            get: { Double(p.location.x) },
                                            set: { updateCoord(id: p.id, x: CGFloat($0), y: nil) }
                                        ), format: .number).textFieldStyle(.roundedBorder)
                                        Text("Y")
                                        TextField("Y", value: Binding(
                                            get: { Double(p.location.y) },
                                            set: { updateCoord(id: p.id, x: nil, y: CGFloat($0)) }
                                        ), format: .number).textFieldStyle(.roundedBorder)
                                    }
                                } else {
                                    Text("Select a point to edit").font(.caption).foregroundColor(.secondary)
                                }
                            }
                            
                            // Path Config
                            Group {
                                ColorPicker("Path Color", selection: binding.color)
                                Toggle("Close Path", isOn: binding.closePath)
                                Toggle("Round Corners", isOn: binding.useRoundedCorners)
                                if binding.wrappedValue.useRoundedCorners {
                                    VStack(alignment: .leading) {
                                        Text("Radius: \(Int(binding.wrappedValue.cornerRadius))").font(.caption)
                                        Slider(value: binding.cornerRadius, in: 0...100)
                                    }
                                    .padding(.leading, 10)
                                }
                            }
                        } else {
                            Text("No Layer Selected").foregroundColor(.secondary)
                        }

                        Divider()
                        
                        // 4. Code Generation
                        Group {
                            HStack {
                                Text("Generated Code").font(.subheadline).bold()
                                Spacer()
                                Button(action: copyToClipboard) { Image(systemName: "doc.on.doc") }
                                .help("Copy to Clipboard")
                            }
                            Text(generateViewCode())
                                .font(.system(size: 10, design: .monospaced))
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(nsColor: .textBackgroundColor))
                                .cornerRadius(4)
                                .textSelection(.enabled)
                        }
                        
                        // Actions
                        HStack {
                            Button("Undo") { undo() }
                                .disabled(undoStack.isEmpty)
                                .keyboardShortcut("z", modifiers: .command) // ⌘ + Z
                            
                            Button("Redo") { redo() }
                                .disabled(redoStack.isEmpty)
                                .keyboardShortcut("z", modifiers: [.command, .shift]) // ⌘ + Shift + Z
                            
                            Spacer()
                            
                            Button("Clear Active") {
                                pushUndoSnapshot()
                                if let index = activeLayerIndex {
                                    layers[index].points.removeAll()
                                    selection = nil
                                }
                            }
                            // 誤操作防止のため、クリアにはショートカットを付けない、あるいはCmd+Deleteなどを検討
                        }
                    }
                    .padding()
                }
            }
            .frame(width: 320)
            .background(Color(nsColor: .controlBackgroundColor))
            .border(Color(nsColor: .separatorColor), width: 1)
        }
    }
    
    // 現在編集可能かどうか
    var isEditable: Bool {
        guard let layer = activeLayer else { return false }
        return !layer.isLocked
    }
    
    var activeLayerIndex: Int? {
        layers.firstIndex(where: { $0.id == activeLayerId })
    }

    // MARK: - Logic Helpers
    
    // Canvas内でのレイヤー描画ロジック
    func drawLayerPath(context: GraphicsContext, layer: Layer) {
        var path = Path()
        let points = layer.points
        
        if !points.isEmpty {
            if layer.useRoundedCorners && points.count >= 3 {
                // 角丸ロジック
                if layer.closePath {
                    let last = points.last!.location
                    let first = points.first!.location
                    let mid = CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2)
                    path.move(to: mid)
                    for i in 0..<points.count {
                        let current = points[i].location
                        let next = points[(i + 1) % points.count].location
                        path.addArc(tangent1End: current, tangent2End: next, radius: layer.cornerRadius)
                    }
                    path.closeSubpath()
                } else {
                    path.move(to: points.first!.location)
                    for i in 1..<(points.count - 1) {
                        let current = points[i].location
                        let next = points[i + 1].location
                        path.addArc(tangent1End: current, tangent2End: next, radius: layer.cornerRadius)
                    }
                    path.addLine(to: points.last!.location)
                }
            } else {
                // 直線ロジック
                path.move(to: points.first!.location)
                for point in points.dropFirst() {
                    path.addLine(to: point.location)
                }
                if layer.closePath {
                    path.closeSubpath()
                }
            }
        }
        
        // 描画
        context.fill(path, with: .color(layer.color.opacity(0.1)))
        context.stroke(path, with: .color(layer.color), lineWidth: 2)
    }

    // 操作系メソッド（レイヤー対応）
    func addLayer() {
        pushUndoSnapshot()
        let newLayer = Layer(name: "Layer \(layers.count + 1)")
        layers.append(newLayer)
        activeLayerId = newLayer.id
        selection = nil
    }
    
    func deleteLayer(id: UUID) {
        guard layers.count > 1 else { return }
        pushUndoSnapshot()
        if let idx = layers.firstIndex(where: { $0.id == id }) {
            layers.remove(at: idx)
            // アクティブレイヤーが消えた場合、別のレイヤーを選択
            if activeLayerId == id {
                activeLayerId = layers.last?.id
                selection = nil
            }
        }
    }
    
    func updateCoord(id: UUID, x: CGFloat?, y: CGFloat?) {
        guard let layerIdx = activeLayerIndex,
              let pointIdx = layers[layerIdx].points.firstIndex(where: { $0.id == id }) else { return }
        
        if !coordEditSnapshotTaken { pushUndoSnapshot(); coordEditSnapshotTaken = true }
        
        if let x = x { layers[layerIdx].points[pointIdx].location.x = x }
        if let y = y { layers[layerIdx].points[pointIdx].location.y = y }
    }
    
    func pushUndoSnapshot(_ snapshot: [Layer]? = nil) {
        let snap = snapshot ?? layers; undoStack.append(snap); redoStack.removeAll()
    }
    
    func undo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append(layers); layers = last
        // 選択中の点が存在しなくなったら選択解除
        if let sel = selection, activeLayer?.points.contains(where: { $0.id == sel }) == false {
            selection = nil
        }
    }
    
    func redo() {
        guard let last = redoStack.popLast() else { return }
        undoStack.append(layers); layers = last
    }
    
    func addPoint(at location: CGPoint) {
        guard let idx = activeLayerIndex else { return }
        pushUndoSnapshot()
        let newPoint = EditorPoint(location: location)
        layers[idx].points.append(newPoint)
        selection = newPoint.id
        isFocused = true
    }
    
    func selectPoint(id: UUID) {
        // アクティブレイヤー内の点のみ選択可能
        if activeLayer?.points.contains(where: { $0.id == id }) == true {
            selection = id
            coordEditSnapshotTaken = false
            isFocused = true
        }
    }
    
    func updatePointPosition(id: UUID, newLocation: CGPoint) {
        guard let layerIdx = activeLayerIndex,
              let pointIdx = layers[layerIdx].points.firstIndex(where: { $0.id == id }) else { return }
        
        var target = newLocation
        let otherPoints = layers[layerIdx].points.filter { $0.id != id }
        
        // スナップ処理（同レイヤー内の他点に対して）
        var foundSnapX: CGFloat? = nil; var foundSnapY: CGFloat? = nil
        for other in otherPoints {
            if abs(other.location.x - target.x) < snapThreshold { target.x = other.location.x; foundSnapX = other.location.x; break }
        }
        for other in otherPoints {
            if abs(other.location.y - target.y) < snapThreshold { target.y = other.location.y; foundSnapY = other.location.y; break }
        }
        snapLines = (foundSnapX, foundSnapY)
        layers[layerIdx].points[pointIdx].location = target
    }
    
    func moveSelection(x: CGFloat, y: CGFloat) {
        guard let layerIdx = activeLayerIndex,
              let id = selection,
              let pointIdx = layers[layerIdx].points.firstIndex(where: { $0.id == id }) else { return }
        
        pushUndoSnapshot()
        layers[layerIdx].points[pointIdx].location.x += x
        layers[layerIdx].points[pointIdx].location.y += y
        snapLines = (nil, nil)
    }
    
    func deleteSelection() {
        guard let layerIdx = activeLayerIndex, let id = selection else { return }
        pushUndoSnapshot()
        layers[layerIdx].points.removeAll(where: { $0.id == id })
        selection = layers[layerIdx].points.last?.id
    }
    
    func copyToClipboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(generateViewCode(), forType: .string)
    }

    // MARK: - Code Generator (Multi-Layer Support)
    func generateViewCode() -> String {
        if layers.flatMap({ $0.points }).isEmpty { return "// Add points to generate code" }
       
        let w = max(canvasSize.width, 1)
        let h = max(canvasSize.height, 1)
        
        func rel(_ p: CGPoint) -> String {
            let rx = p.x / w
            let ry = p.y / h
            return "CGPoint(x: w * \(String(format: "%.3f", rx)), y: h * \(String(format: "%.3f", ry)))"
        }
        
        var fullCode = "import SwiftUI\n\n"
        
        // 各レイヤーごとにShape構造体を生成
        for (index, layer) in layers.enumerated() {
            guard !layer.points.isEmpty else { continue }
            let shapeName = "ShapeLayer\(index + 1)" // レイヤー名などは考慮せず連番でShapeを作る
            
            var code = "struct \(shapeName): Shape {\n"
            code += "    func path(in rect: CGRect) -> Path {\n"
            code += "        var path = Path()\n"
            code += "        let w = rect.width\n"
            code += "        let h = rect.height\n\n"
            
            if layer.useRoundedCorners && layer.points.count >= 3 {
                code += "        let radius: CGFloat = \(Int(layer.cornerRadius))\n"
                
                if layer.closePath {
                    let last = layer.points.last!.location
                    let first = layer.points.first!.location
                    let mid = CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2)
                    
                    code += "        path.move(to: \(rel(mid)))\n"
                    for i in 0..<layer.points.count {
                        let current = layer.points[i].location
                        let next = layer.points[(i + 1) % layer.points.count].location
                        code += "        path.addArc(tangent1End: \(rel(current)), tangent2End: \(rel(next)), radius: radius)\n"
                    }
                    code += "        path.closeSubpath()\n"
                } else {
                    code += "        path.move(to: \(rel(layer.points.first!.location)))\n"
                    for i in 1..<(layer.points.count - 1) {
                        let current = layer.points[i].location
                        let next = layer.points[i + 1].location
                        code += "        path.addArc(tangent1End: \(rel(current)), tangent2End: \(rel(next)), radius: radius)\n"
                    }
                    code += "        path.addLine(to: \(rel(layer.points.last!.location)))\n"
                }
            } else {
                for (i, p) in layer.points.enumerated() {
                    if i == 0 {
                        code += "        path.move(to: \(rel(p.location)))\n"
                    } else {
                        code += "        path.addLine(to: \(rel(p.location)))\n"
                    }
                }
                if layer.closePath {
                    code += "        path.closeSubpath()\n"
                }
            }
            code += "        return path\n"
            code += "    }\n"
            code += "}\n\n"
            fullCode += code
        }
        
        // 統合ビューの生成
        fullCode += "struct GeneratedGraphicsView: View {\n"
        fullCode += "    var body: some View {\n"
        fullCode += "        ZStack {\n"
        
        for (index, layer) in layers.enumerated() {
            guard layer.isVisible && !layer.points.isEmpty else { continue }
            // SwiftUIのColorに近い文字列に変換（簡易的）
            let colorString = layer.color.description.capitalized // 実際はもっと適切な色変換が必要だが、ここでは簡易化
            fullCode += "            // \(layer.name)\n"
            fullCode += "            ShapeLayer\(index + 1)()\n"
            fullCode += "                .fill(Color.blue.opacity(0.1)) // Placeholder color\n"
            fullCode += "                .stroke(Color.blue, lineWidth: 2)\n"
        }
        
        fullCode += "        }\n"
        fullCode += "        .frame(width: \(Int(canvasSize.width)), height: \(Int(canvasSize.height)))\n"
        fullCode += "    }\n"
        fullCode += "}"
        
        return fullCode
    }
}

// MARK: - Components

struct HandleView: View {
    let point: EditorPoint
    let color: Color
    let isSelected: Bool
    var body: some View {
        ZStack {
            Circle()
                .fill(isSelected ? Color.orange : Color.white)
                .stroke(color, lineWidth: 2)
                .frame(width: 12, height: 12)
                .shadow(radius: 2)
        }
        .frame(width: 30, height: 30)
        .contentShape(Circle())
    }
}

struct GridBackground: View {
    let interval: CGFloat
    let size: CGSize
    var body: some View {
        Canvas { context, _ in
            var path = Path()
            for x in stride(from: 0, through: size.width, by: interval) {
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
            }
            for y in stride(from: 0, through: size.height, by: interval) {
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(.gray.opacity(0.2)), lineWidth: 1)
        }
    }
}

#Preview {
    ContentView()
        .frame(width: 900, height: 700)
}
