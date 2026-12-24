import SwiftUI

/// A small colored capsule badge displaying the health status icon and label.
struct HealthStatusBadge: View {
    let status: HealthStatus

    private var color: Color {
        switch status {
        case .healthy: .green
        case .needsAttention: .orange
        case .critical: .red
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.emoji)
            Text(status.label)
        }
        .font(.caption)
        .fontWeight(.medium)
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.12), in: Capsule())
    }
}

#Preview {
    VStack(spacing: 12) {
        HealthStatusBadge(status: .healthy)
        HealthStatusBadge(status: .needsAttention)
        HealthStatusBadge(status: .critical)
    }
    .padding()
}
