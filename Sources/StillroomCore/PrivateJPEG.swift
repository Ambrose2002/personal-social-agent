import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum PrivateJPEG {
    /// Render pixels into a new JPEG. Do not carry EXIF, GPS, IPTC, source filenames, or capture dates.
    public static func make(from data: Data, maximumDimension: Int = 4096) throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maximumDimension
              ] as CFDictionary) else { throw WorkflowError.missingMedia }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else { throw WorkflowError.missingMedia }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw WorkflowError.missingMedia }
        return output as Data
    }
}
