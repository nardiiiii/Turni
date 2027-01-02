import SwiftUI

/// Mostrata quando il database non si apre: non cancella nulla.
struct StorageErrorView: View {
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Impossibile aprire i dati", systemImage: "externaldrive.badge.exclamationmark")
        } description: {
            Text("Turni non riesce a leggere i dati salvati. Non è stato cancellato nulla. Riprova o riavvia l'iPhone; non eliminare l'app, altrimenti perdi i dati.")
        } actions: {
            Button("Riprova", action: retry)
                .buttonStyle(.borderedProminent)
            Link("Assistenza", destination: AppLinks.support)
        }
    }
}
