import CoreGraphics
import Foundation

let url = URL(fileURLWithPath: CommandLine.arguments[1])
var box = CGRect(x: 0, y: 0, width: 22, height: 20)
let consumer = CGDataConsumer(url: url as CFURL)!
let context = CGContext(consumer: consumer, mediaBox: &box, nil)!
context.beginPDFPage(nil)
context.setStrokeColor(CGColor(gray: 0, alpha: 1))
context.setFillColor(CGColor(gray: 0, alpha: 1))
context.setLineWidth(1.35)
context.setLineJoin(.round)
context.addPath(CGPath(roundedRect: CGRect(x: 3.2, y: 6, width: 14.5, height: 12), cornerWidth: 1.8, cornerHeight: 1.8, transform: nil))
context.strokePath()
let deck = CGMutablePath()
deck.move(to: CGPoint(x: 3.2, y: 6))
deck.addLine(to: CGPoint(x: 0.9, y: 2))
deck.addQuadCurve(to: CGPoint(x: 2, y: 1.2), control: CGPoint(x: 0.5, y: 1.2))
deck.addLine(to: CGPoint(x: 19, y: 1.2))
deck.addQuadCurve(to: CGPoint(x: 20, y: 2), control: CGPoint(x: 20.5, y: 1.2))
deck.addLine(to: CGPoint(x: 17.7, y: 6))
deck.closeSubpath()
context.addPath(deck); context.strokePath()
context.move(to: CGPoint(x: 8, y: 2.9)); context.addLine(to: CGPoint(x: 13, y: 2.9)); context.strokePath()
let cloth = CGMutablePath()
cloth.move(to: CGPoint(x: 16, y: 11))
cloth.addCurve(to: CGPoint(x: 21, y: 5), control1: CGPoint(x: 18, y: 13), control2: CGPoint(x: 17, y: 7))
cloth.addQuadCurve(to: CGPoint(x: 17, y: 3.8), control: CGPoint(x: 22, y: 2.8))
cloth.addQuadCurve(to: CGPoint(x: 13.3, y: 6), control: CGPoint(x: 13, y: 3.5))
cloth.addQuadCurve(to: CGPoint(x: 16, y: 11), control: CGPoint(x: 12, y: 7))
cloth.closeSubpath()
context.setBlendMode(.clear); context.addPath(cloth); context.fillPath(); context.setBlendMode(.normal)
context.setFillColor(CGColor(gray: 0, alpha: 1)); context.addPath(cloth); context.strokePath()
let star = CGMutablePath()
for (index, p) in [CGPoint(x: 11, y: 16.5), CGPoint(x: 11.8, y: 14.3), CGPoint(x: 14, y: 13.5), CGPoint(x: 11.8, y: 12.7), CGPoint(x: 11, y: 10.5), CGPoint(x: 10.2, y: 12.7), CGPoint(x: 8, y: 13.5), CGPoint(x: 10.2, y: 14.3)].enumerated() {
    if index == 0 { star.move(to: p) } else { star.addLine(to: p) }
}
star.closeSubpath(); context.addPath(star); context.fillPath()
context.endPDFPage(); context.closePDF()
