import SwiftUI

// MARK: - Geral

struct GeralView: View {
    @ObservedObject var modelo: ModeloApp

    var onlineCount: Int { modelo.estados.values.filter(\.online).count }
    var rodandoCount: Int { modelo.estados.values.filter(\.deskflowRodando).count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Geral")
                    .font(.largeTitle.bold())

                // Resumo
                HStack(spacing: 16) {
                    ResumoCard(titulo: "Máquinas online", valor: "\(onlineCount)/\(modelo.config.maquinas.count)",
                               icone: "wifi", cor: onlineCount == modelo.config.maquinas.count ? .green : .orange)
                    ResumoCard(titulo: "Deskflow rodando", valor: "\(rodandoCount)/\(modelo.config.maquinas.count)",
                               icone: "cursorarrow", cor: rodandoCount == modelo.config.maquinas.count ? .green : .orange)
                    ResumoCard(titulo: "Servidor", valor: modelo.config.maquinas.first { $0.id == modelo.config.servidorID }?.nome ?? "—",
                               icone: "server.rack", cor: .accentColor)
                }

                // Ações rápidas
                GroupBox("Ações rápidas") {
                    VStack(alignment: .leading, spacing: 12) {
                        Button("Ligar Deskflow em todos") { modelo.ligarTodos() }
                        Button("Desligar Deskflow em todos") { modelo.desligarTodos() }
                        Button("Verificar status") { modelo.verificar() }
                            .disabled(modelo.verificando)
                        if modelo.verificando {
                            ProgressView().controlSize(.small)
                        }
                    }
                    .padding(4)
                }

                // Cadeia visual
                GroupBox("Ordem das telas") {
                    CadeiaVisual(modelo: modelo)
                        .padding(4)
                }

                if let msg = modelo.mensagem {
                    Text(msg)
                        .padding(10)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(24)
        }
    }
}

struct ResumoCard: View {
    let titulo: String
    let valor: String
    let icone: String
    let cor: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: icone).foregroundStyle(cor)
                Text(titulo).font(.caption).foregroundStyle(.secondary)
            }
            Text(valor).font(.title2.bold())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }
}

struct CadeiaVisual: View {
    @ObservedObject var modelo: ModeloApp

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(Array(modelo.config.maquinas.enumerated()), id: \.element.id) { idx, m in
                    let estado = modelo.estados[m.id] ?? EstadoMaquina(id: m.id)
                    VStack(spacing: 6) {
                        Circle()
                            .fill(estado.online ? Color.green : Color.gray)
                            .frame(width: 10, height: 10)
                        Text(m.nome).font(.headline)
                        Text(m.id == modelo.config.servidorID ? "Servidor" : "Cliente")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(m.id == modelo.config.servidorID ? Color.accentColor : Color.clear, lineWidth: 2))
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

// MARK: - Máquinas

struct MaquinasView: View {
    @ObservedObject var modelo: ModeloApp

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Máquinas")
                    .font(.largeTitle.bold())
                Text("As 4 máquinas da cadeia. O Deskflow sobe sozinho no login (LaunchAgent).")
                    .foregroundStyle(.secondary)

                ForEach(modelo.config.maquinas) { m in
                    CartaoMaquina(modelo: modelo, maquina: m)
                }
            }
            .padding(24)
        }
    }
}

struct CartaoMaquina: View {
    @ObservedObject var modelo: ModeloApp
    let maquina: Maquina

    var estado: EstadoMaquina { modelo.estados[maquina.id] ?? EstadoMaquina(id: maquina.id) }
    var ehServidor: Bool { maquina.id == modelo.config.servidorID }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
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
            Text("\(maquina.ip) · \(maquina.arquitetura) · macOS \(maquina.macOS) · \(maquina.ramGB) GB · Deskflow \(maquina.versaoDeskflow)")
                .font(.caption).foregroundStyle(.secondary)
            Text(estado.deskflowRodando ? "Deskflow rodando" : "Deskflow parado")
                .font(.caption)
                .foregroundStyle(estado.deskflowRodando ? .green : .secondary)
            HStack {
                Button(estado.deskflowRodando ? "Desligar" : "Ligar") {
                    estado.deskflowRodando ? modelo.desligar(maquina) : modelo.ligar(maquina)
                }
                Button("Acessibilidade") { modelo.abrirAcessibilidade(maquina) }
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(ehServidor ? Color.accentColor : Color.clear, lineWidth: 2))
    }
}

// MARK: - Layout de telas

struct LayoutView: View {
    @ObservedObject var modelo: ModeloApp

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Layout de telas")
                    .font(.largeTitle.bold())
                Text("O displayplacer trava a posição da tela externa do MacBook Air. Se a ordem bagunçar, restaure com um clique.")
                    .foregroundStyle(.secondary)

                GroupBox("Tela externa do Air") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Tela interna em (0,0) · tela externa à direita em (1470,0)")
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Button("Restaurar layout") { modelo.restaurarLayout() }
                            Button("Capturar layout atual") { modelo.recapturarLayout() }
                        }
                        if modelo.config.comandoLayout.isEmpty {
                            Text("Nenhum layout salvo ainda. Use “Capturar layout atual” depois de arrumar as telas em Ajustes → Telas.")
                                .font(.caption).foregroundStyle(.orange)
                        } else {
                            Text("Layout salvo: \(modelo.config.comandoLayout.prefix(80))…")
                                .font(.caption2).foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(4)
                }

                GroupBox("Ordem das telas") {
                    CadeiaVisual(modelo: modelo)
                        .padding(4)
                }

                if let msg = modelo.mensagem {
                    Text(msg)
                        .padding(10)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(24)
        }
    }
}

// MARK: - Permissões

struct PermissoesView: View {
    @ObservedObject var modelo: ModeloApp

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Permissões")
                    .font(.largeTitle.bold())
                Text("Cada Mac precisa do Deskflow em Ajustes → Privacidade e Segurança → Acessibilidade (e Monitoramento de Entrada, se pedir). O botão abre o painel na máquina certa.")
                    .foregroundStyle(.secondary)

                ForEach(modelo.config.maquinas) { m in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(m.nome).font(.headline)
                            Text(m.id == modelo.config.servidorID ? "Servidor" : "Cliente")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Abrir Acessibilidade") { modelo.abrirAcessibilidade(m) }
                    }
                    .padding(12)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(24)
        }
    }
}
