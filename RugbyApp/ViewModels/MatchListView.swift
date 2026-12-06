import SwiftUI

struct MatchListView: View {
    @StateObject private var viewModel = MatchesViewModel()
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.05, green: 0.1, blue: 0.25)
                    .ignoresSafeArea()
                if (viewModel.isLoading == true && viewModel.matches.isEmpty) {
                    ProgressView("Загружаем матчи...")
                        .foregroundStyle(.white)
                }
                else if let error = viewModel.errorMessage {
                    VStack(spacing: 12) {
                        Text("Не удалось загрузить матчи")
                            .font(.headline)
                        
                        Text(error)
                            .font(.caption)
                            .multilineTextAlignment(.center)
                        
                        Button("Попробовать снова") {
                            Task {
                                await viewModel.loadFromFirebase()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .foregroundStyle(.white)
                    .padding()
                }
                else if viewModel.matches.isEmpty == true {
                    Text("Матчей пока нет")
                        .foregroundStyle(.white)
                }
                else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(viewModel.matches) { match in
                                MatchRowView(match: match)
                                    .padding(.horizontal, 2)
                            }
                        }
                    }
                    .refreshable {
                        await viewModel.loadFromFirebase()
                    }
                }
                
            }
            .navigationTitle("Результаты")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color(red: 0.05, green: 0.1, blue: 0.25), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .task {
            await viewModel.updateFirebaseFromParser()
        }
    }
}

#Preview {
    ContentView()
}
