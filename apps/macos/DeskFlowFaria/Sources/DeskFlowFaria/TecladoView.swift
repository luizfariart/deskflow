import SwiftUI

/// Layouts de teclado disponíveis (ID do HIToolbox).
struct LayoutTeclado: Identifiable, Hashable {
    let id: String          // InputSourceID
    let nome: String
    let layoutID: Int       // KeyboardLayout ID
    let modelo: String     // "ANSI" ou "ISO"

    static let todos: [LayoutTeclado] = [
        LayoutTeclado(id: "com.apple.keylayout.USInternationalPC", nome: "U.S. International",
                      layoutID: 317, modelo: "ANSI"),
        LayoutTeclado(id: "com.apple.keylayout.US", nome: "U.S.",
                      layoutID: 0, modelo: "ANSI"),
        LayoutTeclado(id: "com.apple.keylayout.Brazilian-Pro", nome: "Brazilian - Pro",
                      layoutID: 72, modelo: "ISO"),
        LayoutTeclado(id: "com.apple.keylayout.Brazilian", nome: "Brazilian",
                      layoutID: 71, modelo: "ISO"),
    ]
}

struct TecladoView: View {
    @ObservedObject var modelo: ModeloApp
    @State private var layoutAtual: [String: String] = [:]  // id da máquina -> InputSourceID
    @State private var carregando = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Teclado")
                    .font(.largeTitle.bold())
                Text("Layout e modelo de teclado de cada Mac. O Deskflow sincroniza o layout do servidor (Air) para os clientes.")
                    .foregroundStyle(.secondary)

                GroupBox("Aplicar em todos") {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(LayoutTeclado.todos) { layout in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(layout.nome).font(.callout.bold())
                                    Text("Modelo \(layout.modelo)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Aplicar em todos") {
                                    modelo.aplicarLayout(layout, em: modelo.config.maquinas)
                                }
                            }
                            Divider()
                        }
                    }
                    .padding(4)
                }

                Text("Por máquina")
                    .font(.title2.bold())
                ForEach(modelo.config.maquinas) { m in
                    LinhaTeclado(modelo: modelo, maquina: m,
                                 layoutAtual: layoutAtual[m.id],
                                 onChange: { layoutAtual[m.id] = $0 })
                }

                if carregando {
                    ProgressView("Lendo layouts...").controlSize(.small)
                }
            }
            .padding(24)
        }
        .onAppear { carregarLayouts() }
    }

    func carregarLayouts() {
        carregando = true
        let maquinas = modelo.config.maquinas
        Task {
            var resultado: [String: String] = [:]
            for m in maquinas {
                if let id = ServicoSSH.executar(host: m.id,
                    comando: "defaults read com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID 2>/dev/null") {
                    resultado[m.id] = id
                }
            }
            layoutAtual = resultado
            carregando = false
        }
    }
}

struct LinhaTeclado: View {
    @ObservedObject var modelo: ModeloApp
    let maquina: Maquina
    let layoutAtual: String?
    let onChange: (String?) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "keyboard")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(maquina.nome).font(.callout.bold())
                Text(maquina.id == modelo.config.servidorID ? "Servidor (origem do layout)" : "Cliente")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Layout", selection: Binding(
                get: { layoutAtual ?? "" },
                set: { novo in
                    onChange(novo)
                    if let layout = LayoutTeclado.todos.first(where: { $0.id == novo }) {
                        modelo.aplicarLayout(layout, em: [maquina])
                    }
                }
            )) {
                Text("—").tag("")
                ForEach(LayoutTeclado.todos) { layout in
                    Text(layout.nome).tag(layout.id)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 220)
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }
}
