import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Original geometric mark; no font, external icon or traced artwork.
let size = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: size * 4, space: colorSpace,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let bg = CGGradient(colorsSpace: colorSpace, colors: [CGColor(red: 0.20, green: 0.07, blue: 0.11, alpha: 1),
                                                     CGColor(red: 0.045, green: 0.031, blue: 0.04, alpha: 1)] as CFArray,
                    locations: [0,1])!
context.drawLinearGradient(bg, start: CGPoint(x: 0, y: 1024), end: CGPoint(x: 1024, y: 0), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
let mark = CGMutablePath()
mark.move(to: CGPoint(x: 330, y: 280))
mark.addLine(to: CGPoint(x: 330, y: 742))
mark.addLine(to: CGPoint(x: 543, y: 742))
mark.addQuadCurve(to: CGPoint(x: 698, y: 598), control: CGPoint(x: 698, y: 742))
mark.addQuadCurve(to: CGPoint(x: 543, y: 454), control: CGPoint(x: 698, y: 454))
mark.addLine(to: CGPoint(x: 330, y: 454))
context.setStrokeColor(CGColor(red: 0.96, green: 0.35, blue: 0.45, alpha: 1))
context.setLineWidth(76)
context.setLineJoin(.round)
context.setLineCap(.round)
context.addPath(mark)
context.strokePath()
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, context.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))
