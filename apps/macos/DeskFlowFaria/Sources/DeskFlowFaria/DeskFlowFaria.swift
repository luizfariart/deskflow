import SwiftUI

@main
struct DeskFlowFariaApp: App {
    @StateObject private var modelo = ModeloApp()
    var body: some Scene {
        WindowGroup("DeskFlow Faria") {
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
        let localID = config.localID
        Task.detached(priority: .userInitiated) { [weak self] in
            for m in maquinas {
                let online: Bool
                let rodando: Bool
                if m.id == localID {
                    online = true
                    rodando = ServicoLocal.rodando()
                } else {
                    online = ServicoSSH.executar(host: m.id, comando: "echo ok") == "ok"
                    rodando = online ? ServicoSSH.deskflowRodando(host: m.id) : false
                }
                await MainActor.run {
                    self?.estados[m.id] = EstadoMaquina(id: m.id, online: online, deskflowRodando: rodando)
                }
            }
            await MainActor.run { self?.verificando = false }
        }
    }

    func ligar(_ m: Maquina) {
        if m.id == config.localID {
            ServicoLocal.ligar(modo: m.id == config.servidorID ? "server" : "client")
        } else {
            ServicoSSH.ligar(host: m.id, modo: m.id == config.servidorID ? "server" : "client")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.verificar() }
    }

    func desligar(_ m: Maquina) {
        if m.id == config.localID {
            ServicoLocal.desligar()
        } else {
            ServicoSSH.desligar(host: m.id)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.verificar() }
    }

    func ligarTodos() {
        for m in config.maquinas { ligar(m) }
    }

    func desligarTodos() {
        for m in config.maquinas { desligar(m) }
    }

    func restaurarLayout() {
        if ServicoLocal.restaurarLayout(comando: config.comandoLayout) {
            mensagem = "Layout restaurado no MacBook Air."
        } else {
            mensagem = "Nenhum layout salvo. Use “Capturar layout atual”."
        }
    }

    func recapturarLayout() {
        if let cmd = ServicoLocal.capturarLayout(), !cmd.isEmpty {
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

    /// Aplica um layout de teclado numa ou em várias máquinas.
    func aplicarLayout(_ layout: LayoutTeclado, em maquinas: [Maquina]) {
        for m in maquinas {
            if m.id == config.localID {
                ServicoLocal.aplicarLayout(layout)
            } else {
                ServicoSSH.aplicarLayout(host: m.id, layout: layout)
            }
        }
        mensagem = "Layout “\(layout.nome)” aplicado em \(maquinas.count) Mac(s)."
    }

    // MARK: - Editor de layout

    func posicao(de id: String) -> CGPoint {
        if let p = config.posicoes[id] {
            return CGPoint(x: p.x, y: p.y)
        }
        return CGPoint(x: 0.5, y: 0.5)
    }

    func mover(_ id: String, para ponto: CGPoint) {
        config.posicoes[id] = Posicao(x: ponto.x, y: ponto.y)
        config.salvar()
    }

    /// Ordem esquerda → direita a partir das posições no canvas.
    func ordemAtual() -> [String] {
        config.maquinas
            .sorted { posicao(de: $0.id).x < posicao(de: $1.id).x }
            .map(\.id)
    }

    /// Regenera o Deskflow-server.conf na ordem atual e reinicia o servidor.
    func salvarOrdem() {
        let ordem = ordemAtual()
        var linhas = ["section: links"]
        for (i, nome) in ordem.enumerated() {
            linhas.append("\t\(nome):")
            if i > 0 { linhas.append("\t\tleft = \(ordem[i - 1])") }
            if i < ordem.count - 1 { linhas.append("\t\tright = \(ordem[i + 1])") }
        }
        linhas.append("end")
        linhas.append("")
        linhas.append("section: options")
        linhas.append("end")
        let conteudo = linhas.joined(separator: "\n") + "\n"
        let servidor = config.maquinas.first { $0.id == config.servidorID }
        guard let servidor else { return }
        if servidor.id == config.localID {
            let url = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Deskflow/Deskflow-server.conf")
            try? conteudo.write(to: url, atomically: true, encoding: .utf8)
            ServicoLocal.desligar()
            ServicoLocal.ligar(modo: "server")
        } else {
            let b64 = Data(conteudo.utf8).base64EncodedString()
            _ = ServicoSSH.executar(host: servidor.id,
                                     comando: "mkdir -p ~/Library/Deskflow && echo '\(b64)' | base64 -D > ~/Library/Deskflow/Deskflow-server.conf")
            ServicoSSH.desligar(host: servidor.id)
            ServicoSSH.ligar(host: servidor.id, modo: "server")
        }
        mensagem = "Ordem salva: \(ordem.joined(separator: " → "))"
    }
}

enum Secao: String, CaseIterable, Identifiable {
    case geral = "Geral"
    case maquinas = "Máquinas"
    case layout = "Layout de telas"
    case teclado = "Teclado"
    case permissoes = "Permissões"

    var id: String { rawValue }

    var icone: String {
        switch self {
        case .geral: return "gearshape"
        case .maquinas: return "desktopcomputer"
        case .layout: return "rectangle.3.group"
        case .teclado: return "keyboard"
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
            .navigationTitle("DeskFlow Faria")
        } detail: {
            Group {
                switch secao {
                case .geral: GeralView(modelo: modelo)
                case .maquinas: MaquinasView(modelo: modelo)
                case .layout: LayoutView(modelo: modelo)
                case .teclado: TecladoView(modelo: modelo)
                case .permissoes: PermissoesView(modelo: modelo)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { modelo.verificar() }
    }
}
