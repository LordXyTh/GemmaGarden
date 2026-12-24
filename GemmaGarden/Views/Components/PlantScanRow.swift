import SwiftUI

/// A list row showing a plant scan's thumbnail, name, timestamp, and health badge.
struct PlantScanRow: View {
    let scan: PlantScan

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            if let uiImage = UIImage(data: scan.imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray5))
                    .frame(width: 48, height: 48)
                    .overlay {
                        Image(systemName: "leaf")
                            .foregroundStyle(.secondary)
                    }
            }

            // Name + relative date
            VStack(alignment: .leading, spacing: 4) {
                Text(scan.plantName)
                    .font(.body)
                    .fontWeight(.medium)
                    .lineLimit(1)

                Text(scan.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HealthStatusBadge(status: scan.healthStatus)
        }
        .padding(.vertical, 4)
    }
}
