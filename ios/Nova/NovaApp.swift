import SwiftUI

@main
struct NovaApp: App {
    @StateObject private var store = Store()

    init() {
        UITextView.appearance().backgroundColor = .clear   // transparent TextEditor on iOS 15
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @State private var showBook = false

    var body: some View {
        ZStack {
            FloralBackdrop().ignoresSafeArea()
            HomeView(showBook: $showBook)
            FloralVines().ignoresSafeArea().opacity(showBook ? 0 : 1)
            if showBook {
                BookView(onClose: { showBook = false })
                    .transition(.move(edge: .bottom))
                    .zIndex(2)
            }
        }
        .animation(.spring(response: 0.6, dampingFraction: 0.72), value: showBook)
    }
}
