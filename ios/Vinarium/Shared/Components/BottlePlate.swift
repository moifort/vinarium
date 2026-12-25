import Accelerate
import CoreGraphics
import Foundation

/// One channel of a picture, in linear light: the matter a bottle's photograph is worked out
/// in. Everything goes through Accelerate a whole plate or a whole row at a time, so a build
/// without optimisation draws as fast as a shipped one.
struct BottlePlate: Sendable {
    let width: Int
    let height: Int
    var values: [Float]

    var count: Int { width * height }

    init(width: Int, height: Int, values: [Float]) {
        self.width = width
        self.height = height
        self.values = values
    }

    init(width: Int, height: Int, filledWith value: Float = 0) {
        self.init(width: width, height: height, values: [Float](repeating: value, count: width * height))
    }

    // MARK: Arithmetic

    /// The sum of several plates, each with its weight.
    static func blend(_ terms: [(plate: BottlePlate, weight: Float)]) -> BottlePlate {
        var result = vDSP.multiply(terms[0].weight, terms[0].plate.values)
        for term in terms.dropFirst() where term.weight != 0 {
            vDSP.add(multiplication: (term.plate.values, term.weight), result, result: &result)
        }
        return BottlePlate(width: terms[0].plate.width, height: terms[0].plate.height, values: result)
    }

    static func * (a: BottlePlate, b: BottlePlate) -> BottlePlate { a.with(vDSP.multiply(a.values, b.values)) }
    static func + (a: BottlePlate, b: BottlePlate) -> BottlePlate { a.with(vDSP.add(a.values, b.values)) }
    static func - (a: BottlePlate, b: BottlePlate) -> BottlePlate { a.with(vDSP.subtract(a.values, b.values)) }
    static func * (a: BottlePlate, k: Float) -> BottlePlate { a.with(vDSP.multiply(k, a.values)) }
    static func + (a: BottlePlate, k: Float) -> BottlePlate { a.with(vDSP.add(k, a.values)) }

    /// `1 - self`.
    var complement: BottlePlate { with(vDSP.add(1, vDSP.multiply(-1, values))) }

    func clipped(_ range: ClosedRange<Float>) -> BottlePlate { with(vDSP.clip(values, to: range)) }

    /// `e` to the power of minus each value.
    var decay: BottlePlate { with(vForce.exp(vDSP.multiply(-1, values))) }

    /// What lies on `self` once `layer`, already weighted by `cover`, is laid over it.
    func under(_ layer: BottlePlate, cover: BottlePlate) -> BottlePlate { self * cover.complement + layer }

    func with(_ values: [Float]) -> BottlePlate { BottlePlate(width: width, height: height, values: values) }

    // MARK: Rows

    func row(_ y: Int) -> ArraySlice<Float> { values[(y * width)..<((y + 1) * width)] }

    /// The same plate another size, filtered so a thumbnail does not sparkle.
    func scaled(width newWidth: Int, height newHeight: Int) -> BottlePlate {
        guard newWidth != width || newHeight != height else { return self }
        var result = [Float](repeating: 0, count: newWidth * newHeight)
        var source = values
        source.withUnsafeMutableBufferPointer { from in
            result.withUnsafeMutableBufferPointer { to in
                var a = vImage_Buffer(data: from.baseAddress!, height: UInt(height), width: UInt(width), rowBytes: width * 4)
                var b = vImage_Buffer(data: to.baseAddress!, height: UInt(newHeight), width: UInt(newWidth), rowBytes: newWidth * 4)
                vImageScale_PlanarF(&a, &b, nil, vImage_Flags(kvImageEdgeExtend))
            }
        }
        return BottlePlate(width: newWidth, height: newHeight, values: result)
    }

    /// Each row of the result reads one height of this plate, `rows[y]`, stretched so the pixel
    /// `x` reads `offsets[y] + x * steps[y]`. A height outside the plate stays empty.
    func resampled(width newWidth: Int, rows: [Float], offsets: [Float], steps: [Float]) -> BottlePlate {
        let newHeight = rows.count
        var result = [Float](repeating: 0, count: newWidth * newHeight)
        var line = [Float](repeating: 0, count: width)
        var places = [Float](repeating: 0, count: newWidth)
        let last = Float(width - 1) - 0.001
        values.withUnsafeBufferPointer { source in
            result.withUnsafeMutableBufferPointer { target in
                for y in 0..<newHeight where rows[y] > -1 && rows[y] < Float(height) {
                    let place = min(max(rows[y], 0), Float(height - 1) - 0.001)
                    let top = Int(place)
                    var part = place - Float(top), start = offsets[y], step = steps[y], low: Float = 0, high = last
                    let upper = source.baseAddress! + top * width
                    let lower = height > 1 ? upper + width : upper
                    vDSP_vintb(upper, 1, lower, 1, &part, &line, 1, UInt(width))
                    vDSP_vramp(&start, &step, &places, 1, UInt(newWidth))
                    vDSP_vclip(places, 1, &low, &high, &places, 1, UInt(newWidth))
                    vDSP_vlint(line, places, 1, target.baseAddress! + y * newWidth, 1, UInt(newWidth), UInt(width))
                }
            }
        }
        return BottlePlate(width: newWidth, height: newHeight, values: result)
    }

    /// Every row read at the same places.
    func gathered(at places: [Float]) -> BottlePlate {
        let last = Float(width - 1) - 0.001
        let safe = vDSP.clip(places, to: 0...last)
        var result = [Float](repeating: 0, count: places.count * height)
        values.withUnsafeBufferPointer { source in
            result.withUnsafeMutableBufferPointer { target in
                for y in 0..<height {
                    vDSP_vlint(source.baseAddress! + y * width, safe, 1, target.baseAddress! + y * places.count, 1, UInt(places.count), UInt(width))
                }
            }
        }
        return BottlePlate(width: places.count, height: height, values: result)
    }

    var transposed: BottlePlate {
        var result = [Float](repeating: 0, count: count)
        vDSP_mtrans(values, 1, &result, 1, UInt(width), UInt(height))
        return BottlePlate(width: height, height: width, values: result)
    }

    // MARK: Pieces

    func cropped(x: Int, y: Int, width w: Int, height h: Int) -> BottlePlate {
        var result = [Float](repeating: 0, count: w * h)
        values.withUnsafeBufferPointer { source in
            vDSP_mmov(source.baseAddress! + y * width + x, &result, UInt(w), UInt(h), UInt(width), UInt(w))
        }
        return BottlePlate(width: w, height: h, values: result)
    }

    /// Puts `piece` in place at `x`, `y`; what falls outside is lost.
    mutating func replace(x: Int, y: Int, with piece: BottlePlate) {
        let left = max(0, -x), top = max(0, -y)
        let w = min(piece.width, width - x) - left, h = min(piece.height, height - y) - top
        guard w > 0, h > 0 else { return }
        let stride = width
        piece.values.withUnsafeBufferPointer { source in
            values.withUnsafeMutableBufferPointer { target in
                vDSP_mmov(
                    source.baseAddress! + top * piece.width + left, target.baseAddress! + (y + top) * stride + x + left,
                    UInt(w), UInt(h), UInt(piece.width), UInt(stride)
                )
            }
        }
    }

    /// The plate moved by whole pixels, nothing where it came from.
    func shifted(x: Int, y: Int) -> BottlePlate {
        var result = BottlePlate(width: width, height: height)
        result.replace(x: x, y: y, with: self)
        return result
    }

    /// Blurred by a Gaussian of `sigma` pixels.
    func blurred(_ sigma: Float) -> BottlePlate {
        guard sigma > 0.2 else { return self }
        let reach = max(1, Int((sigma * 2.6).rounded(.up)))
        var kernel = (-reach...reach).map { exp(-0.5 * pow(Float($0) / sigma, 2)) }
        let total = vDSP.sum(kernel)
        kernel = vDSP.divide(kernel, total)
        var source = values, result = [Float](repeating: 0, count: count)
        source.withUnsafeMutableBufferPointer { from in
            result.withUnsafeMutableBufferPointer { to in
                var a = vImage_Buffer(data: from.baseAddress!, height: UInt(height), width: UInt(width), rowBytes: width * 4)
                var b = vImage_Buffer(data: to.baseAddress!, height: UInt(height), width: UInt(width), rowBytes: width * 4)
                vImageSepConvolve_PlanarF(
                    &a, &b, nil, 0, 0, kernel, UInt32(kernel.count), kernel, UInt32(kernel.count), 0, 0, vImage_Flags(kvImageEdgeExtend)
                )
            }
        }
        return with(result)
    }
}

// MARK: - Pictures

/// The four bytes of a picture's pixels, before or after the plates.
struct BottlePixels: Sendable {
    let width: Int
    let height: Int
    /// Red, green, blue, alpha; the colours are not multiplied by the alpha.
    private(set) var bytes: [UInt8]

    static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    /// Draws `image` at the size asked for and reads its pixels.
    init?(_ image: CGImage, width: Int? = nil, height: Int? = nil) {
        let w = width ?? image.width, h = height ?? image.height
        guard w > 0, h > 0 else { return nil }
        self.width = w
        self.height = h
        bytes = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: Self.space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.setBlendMode(.copy)
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            var pixels = vImage_Buffer(data: buffer.baseAddress, height: UInt(h), width: UInt(w), rowBytes: w * 4)
            return vImageUnpremultiplyData_RGBA8888(&pixels, &pixels, vImage_Flags(kvImageNoFlags)) == kvImageNoError
        }
        guard drawn else { return nil }
    }

    /// One channel, its bytes as fractions of one.
    func channel(_ index: Int) -> BottlePlate { channel(index, x: 0, y: 0, width: width, height: height) }

    /// One channel of a part of the picture.
    func channel(_ index: Int, x: Int, y: Int, width w: Int, height h: Int) -> BottlePlate {
        var result = [Float](repeating: 0, count: w * h)
        bytes.withUnsafeBufferPointer { source in
            result.withUnsafeMutableBufferPointer { target in
                for line in 0..<h {
                    let start = ((y + line) * width + x) * 4 + index
                    vDSP_vfltu8(source.baseAddress! + start, 4, target.baseAddress! + line * w, 1, UInt(w))
                }
            }
        }
        return BottlePlate(width: w, height: h, values: vDSP.multiply(1 / 255, result))
    }

    /// One channel in linear light.
    func light(_ index: Int) -> BottlePlate {
        var result = [Float](repeating: 0, count: width * height)
        bytes.withUnsafeBufferPointer { vDSP_vfltu8($0.baseAddress! + index, 4, &result, 1, UInt(width * height)) }
        var places = result
        vDSP_vlint(Self.linear, places, 1, &result, 1, UInt(places.count), UInt(Self.linear.count))
        places.removeAll()
        return BottlePlate(width: width, height: height, values: result)
    }

    /// Linear light of each byte, one more entry for the interpolation to read past the end.
    private static let linear: [Float] = (0...256).map { Self.linear(Float(min($0, 255)) / 255) }

    static func linear(_ value: Float) -> Float {
        value <= 0.04045 ? value / 12.92 : powf((value + 0.055) / 1.055, 2.4)
    }

    /// Linear light of a colour written `0xRRGGBB`.
    static func light(_ hex: UInt32) -> SIMD3<Float> {
        SIMD3(linear(Float(hex >> 16 & 255) / 255), linear(Float(hex >> 8 & 255) / 255), linear(Float(hex & 255) / 255))
    }

    // MARK: Printing

    /// The brightness a screen shows for half the square root of a light: highlights
    /// roll off over 0.7 rather than burn.
    private static let print: [UInt8] = (0..<4096).map { index in
        let root = Float(index) / 4095 * 2, light = root * root
        let held = light < 0.7 ? light : 0.7 + 0.3 * (1 - exp(-(light - 0.7) / 0.3))
        let shown = held <= 0.0031308 ? held * 12.92 : 1.055 * powf(held, 1 / 2.4) - 0.055
        return UInt8(min(255, max(0, shown * 255 + 0.5)))
    }

    /// The picture of three plates of light, multiplied by their `alpha`.
    static func picture(_ light: [BottlePlate], alpha: BottlePlate) -> CGImage? {
        let w = alpha.width, h = alpha.height
        let solid = vDSP.clip(alpha.values, to: 1e-4...1)
        var channels = light.map { plate -> [UInt8] in
            var root = vDSP.multiply(0.5, vForce.sqrt(vDSP.clip(vDSP.divide(plate.values, solid), to: 0...4)))
            var bytes = [UInt8](repeating: 0, count: w * h)
            root.withUnsafeMutableBufferPointer { from in
                bytes.withUnsafeMutableBufferPointer { to in
                    var a = vImage_Buffer(data: from.baseAddress!, height: UInt(h), width: UInt(w), rowBytes: w * 4)
                    var b = vImage_Buffer(data: to.baseAddress!, height: UInt(h), width: UInt(w), rowBytes: w)
                    vImageLookupTable_PlanarFtoPlanar8(&a, &b, print, vImage_Flags(kvImageNoFlags))
                }
            }
            return bytes
        }
        var cover = [UInt8](repeating: 0, count: w * h)
        vDSP_vfixru8(vDSP.multiply(255, vDSP.clip(alpha.values, to: 0...1)), 1, &cover, 1, UInt(w * h))
        channels.append(cover)
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let done = pixels.withUnsafeMutableBufferPointer { target -> Bool in
            for (index, channel) in channels.enumerated() {
                channel.withUnsafeBufferPointer { source in
                    var from = vImage_Buffer(data: UnsafeMutableRawPointer(mutating: source.baseAddress!), height: UInt(h), width: UInt(w), rowBytes: w)
                    var to = vImage_Buffer(data: target.baseAddress!, height: UInt(h), width: UInt(w), rowBytes: w * 4)
                    // The mask counts from the last channel: 8 is the first byte.
                    vImageOverwriteChannels_ARGB8888(&from, &to, &to, UInt8(8 >> index), vImage_Flags(kvImageNoFlags))
                }
            }
            var whole = vImage_Buffer(data: target.baseAddress!, height: UInt(h), width: UInt(w), rowBytes: w * 4)
            return vImagePremultiplyData_RGBA8888(&whole, &whole, vImage_Flags(kvImageNoFlags)) == kvImageNoError
        }
        guard done, let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}
