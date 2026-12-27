//
//  ProfilePhoto.swift
//  Apollio
//
//  Created by Zainab Nooh on 20/12/2026.
//

import UIKit

/// Shrinks a chosen picture so it fits in the user's Firestore profile (no Storage on the free plan).
enum ProfilePhoto {
    static let side: CGFloat = 320
    /// The limit in firestore.rules.
    static let maximumBytes = 60_000

    /// A square JPEG cropped from the middle, at most `maximumBytes`. Nil if `data` isn't an image.
    static func compressed(_ data: Data) -> Data? {
        guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0 else { return nil }
        let scale = side / min(image.size.width, image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let square = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            UIColor.white.setFill()   // behind transparent pictures
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2,
                                  width: size.width, height: size.height))
        }
        for quality in [0.8, 0.6, 0.4, 0.2] {
            if let jpeg = square.jpegData(compressionQuality: quality), jpeg.count <= maximumBytes { return jpeg }
        }
        return nil
    }
}
