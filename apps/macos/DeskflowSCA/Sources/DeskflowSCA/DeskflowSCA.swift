import SwiftUI

@main
struct DeskflowSCAApp: App {
    @StateObject private var modelo = ModeloApp()
    var body: some Scene {
        WindowGroup("Deskflow SCA") {
            ContentView(modelo: modelo)
                .frame(minWidth: 820, minHeight: 560)
        }
    }
}

@MainActor
final class ModeloApp: ObservableObject {
    @Published var config: Configuracao
    @Published var estados: [String: EstadoMaquina] = [:]
    @Published var verificando = false
    @Published var mensagem: String?

    init() {
        config = .carregar()
        for m in config.maquinas { estados[m.id] = EstadoMaquina(id: m.id) }
    }

    func verificar() {
        verificando = true
        let maquinas = config.maquinas
        Task.detached(priority: .userInitiated) { [weak self] in
            for m in maquinas {
                let online = ServicoSSH.executar(host: m.id, comando: "echo ok") == "ok"
                let rodando = online ? ServicoSSH.deskflowRodando(host: m.id) : false
                await MainActor.run {
                    self?.estados[m.id] = EstadoMaquina(id: m.id, online: online, deskflowRodando: rodando)
                }
            }
            await MainActor.run { self?.verificando = false }
        }
    }

    func ligar(_ m: Maquina) {
        ServicoSSH.ligar(host: m.id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.verificar() }
    }

    func desligar(_ m: Maquina) {
        ServicoSSH.desligar(host: m.id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.verificar() }
    }

    func ligarTodos() {
        for m in config.maquinas { ServicoSSH.ligar(host: m.id) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.verificar() }
    }

    func desligarTodos() {
        for m in config.maquinas { ServicoSSH.desligar(host: m.id) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.verificar() }
    }

    func restaurarLayout() {
        if ServicoSSH.restaurarLayout(comando: config.comandoLayout) {
            mensagem = "Layout restaurado no MacBook Air."
        } else {
            mensagem = "Nenhum layout salvo. Use “Capturar layout atual”."
        }
    }

    func recapturarLayout() {
        if let cmd = ServicoSSH.capturarLayout(), !cmd.isEmpty {
            config.comandoLayout = cmd
            config.salvar()
            mensagem = "Layout recapturado e salvo."
        } else {
            mensagem = "Não foi possível capturar o layout (displayplacer ausente?)."
        }
    }

    func abrirAcessibilidade(_ m: Maquina) {
        ServicoSSH.abrirAcessibilidade(host: m.id)
    }
}

enum Secao: String, CaseIterable, Identifiable {
    case geral = "Geral"
    case maquinas = "Máquinas"
    case layout = "Layout de telas"
    case permissoes = "Permissões"

    var id: String { rawValue }

    var icone: String {
        switch self {
        case .geral: return "gearshape"
        case .maquinas: return "desktopcomputer"
        case .layout: return "rectangle.3.group"
        case .permissoes: return "lock.shield"
        }
    }
}

struct ContentView: View {
    @ObservedObject var modelo: ModeloApp
    @State private var secao: Secao = .geral

    var body: some View {
        NavigationSplitView {
            List(Secao.allCases, selection: $secao) { s in
                Label(s.rawValue, systemImage: s.icone)
                    .tag(s)
            }
            .navigationTitle("Deskflow SCA")
        } detail: {
            Group {
                switch secao {
                case .geral: GeralView(modelo: modelo)
                case .maquinas: MaquinasView(modelo: modelo)
                case .layout: LayoutView(modelo: modelo)
                case .permissoes: PermissoesView(modelo: modelo)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { modelo.verificar() }
    }
}
