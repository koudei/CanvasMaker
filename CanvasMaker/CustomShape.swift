//
//  CustomShape.swift
//  CanvasMaker
//
//  Created by 西室凱 on 2025/12/09.
//
import SwiftUI

struct CustomShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        path.move(to: CGPoint(x: w * 0.220, y: h * 0.245))
        path.addLine(to: CGPoint(x: w * 0.628, y: h * 0.252))
        path.addLine(to: CGPoint(x: w * 0.632, y: h * 0.567))
        path.addLine(to: CGPoint(x: w * 0.373, y: h * 0.703))
        path.addLine(to: CGPoint(x: w * 0.106, y: h * 0.484))
        path.closeSubpath()
        return path
    }
}

struct CustomShapeView: View {
    var body: some View {
        CustomShape()
            .stroke(Color.blue, lineWidth: 2)
            .background(CustomShape().fill(Color.blue.opacity(0.1)))
            .frame(width: 300, height: 300)
    }
}
