import Foundation

enum CausticsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let phase = context.phase
        let complexity = context.complexity
        var value = input.value
        var highlight = 0.0
        let shadow = 0.0
        let spaceLight = 0.0
        let causticsFrequency = context.causticsFrequency
        let causticsDistortion = context.causticsDistortion
        let x = (point.x - 0.5) * WallpaperCanvas.aspect
        let y = point.y - 0.5
        let a = sin(x * causticsFrequency + causticsDistortion * sin(y * 4 + phase) + phase)
        let b = sin(y * causticsFrequency - causticsDistortion * sin(x * 4 - phase) - phase)
        let interference = (a + b) * 0.5
        let glint = pow(max(0, 1 - abs(interference) * (3 + 5 * complexity)), 2)
        value = 0.5 + value * 0.25 + interference * 0.25
        highlight = glint * (0.12 + 0.14 * complexity)
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
