import SwiftUI

struct SafePathSlider: View {
    @Binding var value: CGFloat
    let knobSize: CGFloat = 20
    
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let rect = geometry.frame(in: .local)
            let horizontalPadding = knobSize / 2
            
            // ★修正1: 始点の座標を明確に変数にしておく
            let startPoint = CGPoint(x: horizontalPadding, y: rect.midY)
            
            // パス生成（始点のX座標を渡す）
            let path = createWavePath(in: rect, startPoint: startPoint, padding: horizontalPadding)
            
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .glassEffect(.clear,in: Rectangle())
                // 背景
                path.stroke(Color.gray.opacity(0.3), lineWidth: 4)
                
                // 進捗
                path.trim(from: 0, to: value)
                    .stroke(Color(red:0,green:value,blue:value), lineWidth: 4)
                    .shadow(color:.blue,radius:4)
                    .shadow(color: .blue, radius: 7)
//                    .glassEffect(.regular,in:path.trim(from: 0, to: value).stroke(lineWidth: 5))
                
                // つまみ
                let trimmedPath = path
                    .trim(from: 0, to: value)
                    .path(in: rect)
                
                // ★修正2: currentPointが nil (0の時) なら startPoint を使う
                let knobPosition = trimmedPath.currentPoint ?? startPoint
                
                SimpleKnobShape()
                    .fill(Color.green)
                    .frame(width: 300, height: 300)
                    
                    .shadow(color:.green,radius:3)
                    .shadow(color:Color.green ,radius: 10)
                    .shadow(color:Color.green ,radius: 15)
                    .glassEffect(.clear,in:SimpleKnobShape())
                    .scaleEffect(0.1)
                    .position(knobPosition) // 計算済みの位置を使用
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let activeWidth = width - (horizontalPadding * 2)
                        let relativeX = drag.location.x - horizontalPadding
                        let progress = relativeX / activeWidth
                        self.value = min(max(progress, 0), 1)
                    }
            )
        }
        .frame(height: 50)
    }
    
    // 引数を startPoint に変更してわかりやすくしました
    func createWavePath(in rect: CGRect, startPoint: CGPoint, padding: CGFloat) -> Path {
        var path = Path()
        
        // 終点の計算
        let endX = rect.width - padding
        let endPoint = CGPoint(x: endX, y: startPoint.y)
        
        path.move(to: startPoint)
        
        path.addCurve(
            to: endPoint,
            control1: CGPoint(x: startPoint.x + (endX - startPoint.x) * 0.25, y: rect.minY),
            control2: CGPoint(x: startPoint.x + (endX - startPoint.x) * 0.75, y: rect.maxY)
        )
        return path
    }
}

// プレビュー
struct SafePathSlider_Previews: View {
    
    @State var val1: CGFloat = 0
    var body: some View {
        ZStack{
            Color.black.ignoresSafeArea()
            VStack {
                Text("\(val1)")
                    .foregroundStyle(.white)
                    .colorScheme(ColorScheme.light)
                Slider(value: $val1, in: 0...1)
                    .frame(width:100)
                // 0.0 (左端) のテスト
                SafePathSlider(value: $val1)
                    .padding()
//                    .frame(width:110)
                
                // 0.5 (中央) のテスト
                SafePathSlider(value: .constant(0.5))
                    .padding()
                
                // 1.0 (右端) のテスト
                SafePathSlider(value: .constant(1.0))
                    .padding()
            }
        }
    }
}

#Preview{
    SafePathSlider_Previews()
}
