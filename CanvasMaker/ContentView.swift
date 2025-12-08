//
//  ContentView.swift
//  CanvasMaker
//
//  Created by 西室凱 on 2025/12/08.
//
import SwiftUI

// データモデル: 識別可能な点
struct EditorPoint: Identifiable, Equatable {
    let id = UUID()
    var location: CGPoint
}

struct ContentView: View {
    // MARK: - State
    // キャンバス設定
    @State private var canvasSize: CGSize = CGSize(width: 300, height: 300)
    
    // データ
    @State private var points: [EditorPoint] = []
    @State private var selection: UUID?
    @State private var snapLines: (x: CGFloat?, y: CGFloat?) = (nil, nil)
    @FocusState private var isFocused: Bool

    // パス設定
    @State private var closePath: Bool = true
    @State private var useRoundedCorners: Bool = false // 追加: 角丸ON/OFF
    @State private var cornerRadius: CGFloat = 20.0    // 追加: 角丸の半径

    // 履歴
    @State private var undoStack: [[EditorPoint]] = []
    @State private var redoStack: [[EditorPoint]] = []
    
    // ドラッグ状態
    @State private var isDraggingPoint = false
    @State private var dragStartSnapshot: [EditorPoint]? = nil
    @State private var coordEditSnapshotTaken = false
    
    // 設定定数
    let snapThreshold: CGFloat = 10.0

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
                            addPoint(at: location)
                        }

                    // 1. グリッド
                    GridBackground(interval: 50, size: canvasSize)
                        .allowsHitTesting(false)
                    
                    // 2. パス・プレビュー描画
                    Canvas { context, size in
                        var path = Path()
                        
                        if !points.isEmpty {
                            if useRoundedCorners && points.count >= 3 {
                                // --- 角丸描画ロジック ---
                                if closePath {
                                    // 閉じたパスの角丸: 始点と終点の中間からスタートすることで最初の角も丸める
                                    let last = points.last!.location
                                    let first = points.first!.location
                                    let mid = CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2)
                                    
                                    path.move(to: mid)
                                    
                                    for i in 0..<points.count {
                                        let current = points[i].location
                                        let next = points[(i + 1) % points.count].location
                                        path.addArc(tangent1End: current, tangent2End: next, radius: cornerRadius)
                                    }
                                    path.closeSubpath()
                                } else {
                                    // 開いたパスの角丸: 最初と最後はそのまま、中間地点のみ丸める
                                    path.move(to: points.first!.location)
                                    for i in 1..<(points.count - 1) {
                                        let current = points[i].location
                                        let next = points[i + 1].location
                                        path.addArc(tangent1End: current, tangent2End: next, radius: cornerRadius)
                                    }
                                    path.addLine(to: points.last!.location)
                                }
                            } else {
                                // --- 通常の直線描画ロジック ---
                                path.move(to: points.first!.location)
                                for point in points.dropFirst() {
                                    path.addLine(to: point.location)
                                }
                                if closePath {
                                    path.closeSubpath()
                                }
                            }
                        }
                        
                        context.fill(path, with: .color(.blue.opacity(0.1)))
                        context.stroke(path, with: .color(.blue), lineWidth: 2)
                    }
                    .allowsHitTesting(false)

                    // 3. スナップガイド (省略なし)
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

                    // 4. 操作ハンドル (変更なし)
                    ForEach(points) { point in
                        HandleView(point: point, isSelected: selection == point.id)
                            .position(point.location)
                            .highPriorityGesture(
                                DragGesture(coordinateSpace: .named("CanvasSpace"))
                                    .onChanged { value in
                                        if !isDraggingPoint {
                                            dragStartSnapshot = points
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
                            .onTapGesture { selectPoint(id: point.id) }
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
            .onKeyPress(.leftArrow)  { moveSelection(x: -1, y: 0); return .handled }
            .onKeyPress(.rightArrow) { moveSelection(x: 1, y: 0); return .handled }
            .onKeyPress(.upArrow)    { moveSelection(x: 0, y: -1); return .handled }
            .onKeyPress(.downArrow)  { moveSelection(x: 0, y: 1); return .handled }
            .onKeyPress(.delete)     { deleteSelection(); return .handled }
            .onAppear { isFocused = true }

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

                        // 2. Point Info (省略なし)
                        Group {
                            Text("Points: \(points.count)").font(.subheadline).bold()
                            if let sel = selection, let p = points.first(where: { $0.id == sel }) {
                                Text(String(format: "Selected: (%.1f, %.1f)", p.location.x, p.location.y))
                                    .font(.caption).monospacedDigit()
                                HStack {
                                    Text("X")
                                    TextField("X", value: Binding(
                                        get: { Double(p.location.x) }, set: { updateCoord(id: p.id, x: CGFloat($0), y: nil) }
                                    ), format: .number).textFieldStyle(.roundedBorder)
                                    Text("Y")
                                    TextField("Y", value: Binding(
                                        get: { Double(p.location.y) }, set: { updateCoord(id: p.id, x: nil, y: CGFloat($0)) }
                                    ), format: .number).textFieldStyle(.roundedBorder)
                                }
                            } else {
                                Text("Select a point to edit").font(.caption).foregroundColor(.secondary)
                            }
                        }
                        Divider()
                        
                        // 3. Path Config
                        Group {
                            Text("Path Settings").font(.subheadline).bold()
                            
                            Toggle("Close Path", isOn: $closePath)
                            
                            // --- 追加: 角丸設定 ---
                            Toggle("Round Corners", isOn: $useRoundedCorners)
                            
                            if useRoundedCorners {
                                VStack(alignment: .leading) {
                                    Text("Radius: \(Int(cornerRadius))")
                                        .font(.caption)
                                    Slider(value: $cornerRadius, in: 0...100)
                                }
                                .padding(.leading, 10)
                            }
                        }

                        Divider()
                        
                        // 4. Code Generation
                        Group {
                            HStack {
                                Text("Generated Shape Code").font(.subheadline).bold()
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
                            Button("Undo") { undo() }.disabled(undoStack.isEmpty)
                            Button("Redo") { redo() }.disabled(redoStack.isEmpty)
                            Spacer()
                            Button("Clear") { pushUndoSnapshot(); points.removeAll(); selection = nil }
                        }
                    }
                    .padding()
                }
            }
            .frame(width: 300)
            .background(Color(nsColor: .controlBackgroundColor))
            .border(Color(nsColor: .separatorColor), width: 1)
        }
    }

    // MARK: - Logic Helpers (省略なし)
    func updateCoord(id: UUID, x: CGFloat?, y: CGFloat?) {
        guard let idx = points.firstIndex(where: { $0.id == id }) else { return }
        if !coordEditSnapshotTaken { pushUndoSnapshot(); coordEditSnapshotTaken = true }
        if let x = x { points[idx].location.x = x }
        if let y = y { points[idx].location.y = y }
    }
    func pushUndoSnapshot(_ snapshot: [EditorPoint]? = nil) {
        let snap = snapshot ?? points; undoStack.append(snap); redoStack.removeAll()
    }
    func undo() {
        guard let last = undoStack.popLast() else { return }
        redoStack.append(points); points = last
        if let sel = selection, points.first(where: { $0.id == sel }) == nil { selection = nil }
    }
    func redo() {
        guard let last = redoStack.popLast() else { return }
        undoStack.append(points); points = last
    }
    func addPoint(at location: CGPoint) {
        pushUndoSnapshot(); let newPoint = EditorPoint(location: location)
        points.append(newPoint); selection = newPoint.id; isFocused = true
    }
    func selectPoint(id: UUID) {
        selection = id; coordEditSnapshotTaken = false; isFocused = true
    }
    func updatePointPosition(id: UUID, newLocation: CGPoint) {
        guard let index = points.firstIndex(where: { $0.id == id }) else { return }
        var target = newLocation
        let otherPoints = points.filter { $0.id != id }
        var foundSnapX: CGFloat? = nil; var foundSnapY: CGFloat? = nil
        for other in otherPoints {
            if abs(other.location.x - target.x) < snapThreshold { target.x = other.location.x; foundSnapX = other.location.x; break }
        }
        for other in otherPoints {
            if abs(other.location.y - target.y) < snapThreshold { target.y = other.location.y; foundSnapY = other.location.y; break }
        }
        snapLines = (foundSnapX, foundSnapY); points[index].location = target
    }
    func moveSelection(x: CGFloat, y: CGFloat) {
        guard let id = selection, let index = points.firstIndex(where: { $0.id == id }) else { return }
        pushUndoSnapshot(); points[index].location.x += x; points[index].location.y += y; snapLines = (nil, nil)
    }
    func deleteSelection() {
        pushUndoSnapshot()
        if let id = selection { points.removeAll(where: { $0.id == id }); selection = points.last?.id }
    }
    func copyToClipboard() {
        let pasteboard = NSPasteboard.general; pasteboard.clearContents(); pasteboard.setString(generateViewCode(), forType: .string)
    }

    // MARK: - Code Generator (Corner Radius 対応)
    func generateViewCode() -> String {
        if points.isEmpty { return "// Add points to generate code" }
       
        let shapeName = "CustomShape"
        var code = "struct \(shapeName): Shape {\n"
        code += "    func path(in rect: CGRect) -> Path {\n"
        code += "        var path = Path()\n"
        code += "        let w = rect.width\n"
        code += "        let h = rect.height\n\n"
       
        let w = max(canvasSize.width, 1)
        let h = max(canvasSize.height, 1)
        
        // ヘルパー: 相対座標文字列の生成
        func rel(_ p: CGPoint) -> String {
            let rx = p.x / w
            let ry = p.y / h
            return "CGPoint(x: w * \(String(format: "%.3f", rx)), y: h * \(String(format: "%.3f", ry)))"
        }

        if useRoundedCorners && points.count >= 3 {
            // --- 角丸用コード生成 ---
            code += "        let radius: CGFloat = \(Int(cornerRadius))\n\n"
            
            if closePath {
                let last = points.last!.location
                let first = points.first!.location
                let mid = CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2)
                
                code += "        // Start at midpoint between last and first to round the first corner\n"
                code += "        path.move(to: \(rel(mid)))\n\n"
                
                for i in 0..<points.count {
                    let current = points[i].location
                    let next = points[(i + 1) % points.count].location
                    code += "        path.addArc(tangent1End: \(rel(current)), tangent2End: \(rel(next)), radius: radius)\n"
                }
                code += "        path.closeSubpath()\n"
                
            } else {
                // Open path
                code += "        path.move(to: \(rel(points.first!.location)))\n"
                for i in 1..<(points.count - 1) {
                    let current = points[i].location
                    let next = points[i + 1].location
                    code += "        path.addArc(tangent1End: \(rel(current)), tangent2End: \(rel(next)), radius: radius)\n"
                }
                code += "        path.addLine(to: \(rel(points.last!.location)))\n"
            }
            
        } else {
            // --- 通常直線コード生成 ---
            for (i, p) in points.enumerated() {
                if i == 0 {
                    code += "        path.move(to: \(rel(p.location)))\n"
                } else {
                    code += "        path.addLine(to: \(rel(p.location)))\n"
                }
            }
            if closePath {
                code += "        path.closeSubpath()\n"
            }
        }
       
        code += "        return path\n"
        code += "    }\n"
        code += "}\n\n"
        
        // Preview View
        code += "struct \(shapeName)View: View {\n"
        code += "    var body: some View {\n"
        code += "        \(shapeName)()\n"
        code += "            .stroke(Color.blue, lineWidth: 2)\n"
        code += "            .background(\(shapeName)().fill(Color.blue.opacity(0.1)))\n"
        code += "            .frame(width: \(Int(canvasSize.width)), height: \(Int(canvasSize.height)))\n"
        code += "    }\n"
        code += "}"
       
        return code
    }
}

// HandleView, GridBackground は変更なし
struct HandleView: View {
    let point: EditorPoint
    let isSelected: Bool
    var body: some View {
        ZStack {
            Circle().fill(isSelected ? Color.orange : Color.white).stroke(Color.blue, lineWidth: 2).frame(width: 12, height: 12).shadow(radius: 2)
        }
        .frame(width: 30, height: 30).contentShape(Circle())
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
        .frame(width: 800, height: 600)
}
