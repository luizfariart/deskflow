import SwiftUI

@main
struct DeskflowSCAApp: App {
    @StateObject private var modelo = ModeloApp()
    var body: some Scene {
        WindowGroup("Deskflow SCA") {
            ContentView(modelo: modelo)
                .frame(minWidth: 760, minHeight: 560)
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

    func restaurarLayout() {
        if ServicoSSH.restaurarLayout(comando: config.comandoLayout) {
            mensagem = "Layout restaurado no MacBook Air."
        } else {
            mensagem = "Nenhum comando de layout salvo. Use “Recapturar layout”."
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

struct ContentView: View {
    @ObservedObject var modelo: ModeloApp

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Deskflow SCA")
                    .font(.largeTitle.bold())
                Text("Mouse e teclado do MacBook Air controlando os 4 Macs, na ordem física das telas.")
                    .foregroundStyle(.secondary)

                CadeiaView(modelo: modelo)

                if let msg = modelo.mensagem {
                    Text(msg).padding(10)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }

                HStack {
                    Button("Verificar status") { modelo.verificar() }
                        .disabled(modelo.verificando)
                    Button("Restaurar layout do Air") { modelo.restaurarLayout() }
                    Button("Recapturar layout atual") { modelo.recapturarLayout() }
                    Spacer()
                    Text("Servidor: \(modelo.config.maquinas.first { $0.id == modelo.config.servidorID }?.nome ?? "—")")
                        .foregroundStyle(.secondary)
                }

                Text("Permissões")
                    .font(.title2.bold())
                Text("Cada Mac precisa do Deskflow em Ajustes → Privacidade e Segurança → Acessibilidade (e Monitoramento de Entrada, se pedir). O botão abre o painel na máquina certa.")
                    .foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .onAppear { modelo.verificar() }
    }
}

struct CadeiaView: View {
    @ObservedObject var modelo: ModeloApp

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ordem das telas (esquerda → direita)")
                .font(.title2.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(Array(modelo.config.maquinas.enumerated()), id: \.element.id) { idx, m in
                        CartaoMaquina(modelo: modelo, maquina: m)
                        if idx < modelo.config.maquinas.count - 1 {
                            Image(systemName: "arrow.right")
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }
}

struct CartaoMaquina: View {
    @ObservedObject var modelo: ModeloApp
    let maquina: Maquina

    var estado: EstadoMaquina { modelo.estados[maquina.id] ?? EstadoMaquina(id: maquina.id) }
    var ehServidor: Bool { maquina.id == modelo.config.servidorID }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Circle()
                    .fill(estado.online ? Color.green : Color.gray)
                    .frame(width: 10, height: 10)
                Text(maquina.nome).font(.headline)
                Spacer()
                Text(ehServidor ? "SERVIDOR" : "CLIENTE")
                    .font(.caption.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(ehServidor ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.15),
                                 in: Capsule())
            }
            Text("\(maquina.ip) · \(maquina.arquitetura) · macOS \(maquina.macOS) · \(maquina.ramGB) GB")
                .font(.caption).foregroundStyle(.secondary)
            Text("Deskflow \(maquina.versaoDeskflow) · \(estado.deskflowRodando ? "rodando" : "parado")")
                .font(.caption)
                .foregroundStyle(estado.deskflowRodando ? .green : .secondary)
            HStack {
                Button(estado.deskflowRodando ? "Desligar" : "Ligar") {
                    estado.deskflowRodando ? modelo.desligar(maquina) : modelo.ligar(maquina)
                }
                Button("Acessibilidade") { modelo.abrirAcessibilidade(maquina) }
            }
        }
        .padding(12)
        .frame(width: 230)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(ehServidor ? Color.accentColor : Color.clear, lineWidth: 2))
    }
}
