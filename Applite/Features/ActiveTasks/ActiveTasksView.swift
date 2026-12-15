//
//  ActiveTasksView.swift
//  Applite
//
//  Created by Milán Várady on 2023. 08. 12..
//

import SwiftUI

/// Görevler: running and queued brew operations, and failures until dismissed.
struct ActiveTasksView: View {
    @Environment(CaskManager.self) var caskManager

    @State private var showingStopConfirm = false

    var body: some View {
        VStack(spacing: 0) {
            if let batch = caskManager.batchProgress {
                HStack {
                    Label {
                        if batch.isUpdate {
                            Text("Güncelleniyor: \(batch.completed)/\(batch.total)", comment: "Bulk update progress header (done/total)")
                        } else {
                            Text("Yükleniyor: \(batch.completed)/\(batch.total)", comment: "Bulk install progress header (done/total)")
                        }
                    } icon: {
                        Image(systemName: "square.stack.3d.down.forward")
                    }
                    .font(.headline)
                    .foregroundStyle(.secondary)

                    Spacer()

                    Button(role: .destructive) {
                        showingStopConfirm = true
                    } label: {
                        Label("Durdur", systemImage: "stop.fill")
                    }
                    .confirmationDialog(
                        "Toplu işlem durdurulsun mu?",
                        isPresented: $showingStopConfirm,
                        titleVisibility: .visible
                    ) {
                        Button("Kalan \(batch.total - batch.completed) uygulamayı durdur", role: .destructive) {
                            caskManager.cancelBatch()
                        }
                        Button("Devam et", role: .cancel) { }
                    } message: {
                        Text("Bitmiş olanlar yüklü kalır; kalanlar iptal edilir.", comment: "Batch stop confirmation message")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
            }

            AppGridView(casks: caskManager.activeTasks.map(\.viewModel), appRole: .update)
        }
        .overlay {
            if caskManager.activeTasks.isEmpty {
                ContentUnavailableView(
                    "Süren görev yok",
                    systemImage: "checklist.checked",
                    description: Text("Yükleme, güncelleme ve kaldırma işlemleri sürerken burada görünür.")
                )
            }
        }
        .navigationTitle("Görevler")
    }
}

#Preview {
    ActiveTasksView()
}
