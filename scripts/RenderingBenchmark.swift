import CoreGraphics
import Foundation

@main
struct RenderingBenchmark {
    static func main() throws {
        guard GradientGPU.isAvailable else {
            print("Metal compute is unavailable; benchmark requires a GPU-enabled Mac.")
            return
        }
        let size = CommandLine.arguments.dropFirst().first.flatMap(Int.init) ?? 1024
        guard (64...8192).contains(size) else {
            throw BenchmarkError.invalidSize
        }
        let source = WallpaperComposition(gradient: GradientGenerator.generate(seed: 123, selection: .linear))
        print("Warm render, \(size) × \(size), median of three runs (seconds)")
        print("Generator\tCPU\tGPU\tSpeedup")
        for generator in WallpaperGeneration.definitions {
            guard var composition = generator.id == GradientGenerator.id ? source :
                WallpaperGeneration.switching(source, to: generator.id, seed: 777) else { throw BenchmarkError.invalidGenerator(generator.id) }
            composition.adjustments = WallpaperAdjustments(complexity: 55, tone: .default)
            func render(_ backend: GradientRenderer.Backend, size: Int) throws {
                _ = try GradientRenderer.image(for: composition.gradient, width: size, height: size,
                    adjustments: composition.adjustments, generatorID: generator.id,
                    objects: composition.objects, natureOptions: composition.natureOptions ?? NatureOptions(), backend: backend)
            }
            // Warm both paths and lazily loaded planet textures outside the measurement.
            try render(.cpu, size: 128)
            func measure(_ backend: GradientRenderer.Backend) throws -> Double {
                var times: [Double] = []
                for _ in 0..<3 {
                    let start = ProcessInfo.processInfo.systemUptime
                    try render(backend, size: size)
                    times.append(ProcessInfo.processInfo.systemUptime - start)
                }
                return times.sorted()[1]
            }
            let cpu = try measure(.cpu)
            guard GradientGPU.supports(generator.id) else {
                print("\(generator.name)\t\(String(format: "%.4f", cpu))\t—\tCPU only")
                continue
            }
            do {
                try render(.gpu, size: 128)
                let gpu = try measure(.gpu)
                print("\(generator.name)\t\(String(format: "%.4f", cpu))\t\(String(format: "%.4f", gpu))\t\(String(format: "%.1f×", cpu / gpu))")
            } catch GradientRenderer.RenderError.gpuUnavailable {
                print("\(generator.name)\t\(String(format: "%.4f", cpu))\t—\tCPU only")
            }
        }
    }

    enum BenchmarkError: Error { case invalidSize, invalidGenerator(String) }
}
