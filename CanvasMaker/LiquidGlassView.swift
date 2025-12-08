//
//  LiquidGlassView.swift
//  CanvasMaker
//
//  Created by 西室凱 on 2025/12/08.
//

import SwiftUI

fileprivate let mainLightColor: Color = .cyan
fileprivate let secondaryLightColor: Color = .blue
fileprivate let coreWhite: Color = .white


struct LiquidGlassView: View {
    var body: some View {
        ZStack{
            LinearGradient(
                            colors: [Color(red: 0.05, green: 0.05, blue: 0.1), Color.black],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .ignoresSafeArea()
//            Circle()
//                .fill(Color.red)
            
            LiquidGlassShape()
                .fill(Color.blue.opacity(0.5))
                .glassEffect(.clear, in:LiquidGlassShape())
                .backgroundExtensionEffect()
            CustomShape()
                .fill(Color.red.opacity(0.4))
                .glassEffect(.clear,in:CustomShape())
                .backgroundExtensionEffect()
                .mask{
                    Text("aaAAAAA")
                        .font(Font.system(size: 100))
                    Text("aaAAaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaAAA")
                        .font(Font.system(size: 10))
                    Text("aaAAaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaAAA")
                        .font(Font.system(size: 10))
                    Text("aaAAAaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaAA")
                        .font(Font.system(size: 10))
                    Text("aaAAAaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaAA")
                        .font(Font.system(size: 10))
                    Text("aaAAAAA")
                        .font(Font.system(size: 10))
                    Text("aaAAAAA")
                        .font(Font.system(size: 10))
                    Text("aaAAAAA")
                        .font(Font.system(size: 10))
                }
            
        }
    }
}

struct LiquidGlassShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 49.6, y: 74.2))
        path.addLine(to: CGPoint(x: 249.6, y: 74.2))
        path.addLine(to: CGPoint(x: 249.6, y: 222.5))
        path.addLine(to: CGPoint(x: 49.6, y: 222.5))
        path.closeSubpath()
        return path
    }
}

#Preview{
    LiquidGlassView()
}
