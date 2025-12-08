//
//  SimpleKnobShape.swift
//  CanvasMaker
//
//  Created by 西室凱 on 2025/12/09.
//


//
//  SliderNob.swift
//  PrismUI
//
//  Created by 西室凱 on 2025/12/09.
//
import SwiftUI

struct SimpleKnobShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        let radius: CGFloat = 49

        // Start at midpoint between last and first to round the first corner
        path.move(to: CGPoint(x: w * 0.333, y: h * 0.500))

        path.addArc(tangent1End: CGPoint(x: w * 0.333, y: h * 0.167), tangent2End: CGPoint(x: w * 0.667, y: h * 0.167), radius: radius)
        path.addArc(tangent1End: CGPoint(x: w * 0.667, y: h * 0.167), tangent2End: CGPoint(x: w * 0.667, y: h * 0.833), radius: radius)
        path.addArc(tangent1End: CGPoint(x: w * 0.667, y: h * 0.833), tangent2End: CGPoint(x: w * 0.333, y: h * 0.833), radius: radius)
        path.addArc(tangent1End: CGPoint(x: w * 0.333, y: h * 0.833), tangent2End: CGPoint(x: w * 0.333, y: h * 0.167), radius: radius)
        path.closeSubpath()
        return path
    }
}

//使用例
struct SimpleKnobView: View {
    var body: some View {
        ZStack {
            Color.black
            SimpleKnobShape()
                .fill(Color.red.opacity(0.7))
                .frame(width:300, height:300)
                .shadow(color:.red, radius:10)
                .offset(x: 20, y: 20)
            SimpleKnobShape()
                .fill(Color.green.opacity(0.7))
                .frame(width:300, height:300)
//                .shadow(color:Color.blue, radius:10)
//                .shadow(color:Color.green, radius:10,x:-10,y:-10)
//                .shadow(color:Color.red, radius:11,x:10,y:10)
                .glassEffect(.clear,in:SimpleKnobShape())
//                .scaleEffect(0.5)
                
        }
    }
}

#Preview {
    SimpleKnobView()
}
