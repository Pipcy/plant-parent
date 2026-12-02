import SwiftUI

struct SplashView: View {
    @State private var isVisible = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Image("SplashLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 168, height: 168)
                    .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                    .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
                    .scaleEffect(isVisible ? 1 : 0.86)
                    .opacity(isVisible ? 1 : 0)

                VStack(spacing: 8) {
                    Text("Plant Parent")
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .foregroundStyle(Color(red: 0.72, green: 0.92, blue: 0.42))

                    Text("Grow with care")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.72))
                }
                .opacity(isVisible ? 1 : 0)
                .offset(y: isVisible ? 0 : 10)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) {
                isVisible = true
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Plant Parent")
    }
}

#Preview {
    SplashView()
}
