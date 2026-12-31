import SwiftUI

/// Posição de um dispositivo no editor de layout (ponto no canvas).
struct Posicao: Codable, Hashable {
    var x: Double
    var y: Double
}

/// Desenho de um Mac (estilo Apple): iMac, MacBook ou tela externa.
struct DesenhoMac: View {
    let tipo: String  // "imac" | "macbook" | "externa"
    let nome: String
    let resolucao: String
    let ehServidor: Bool
    let online: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                switch tipo {
                case "imac": DesenhoIMac()
                case "externa": DesenhoExterna()
                default: DesenhoMacBook()
                }
                if ehServidor {
                    Image(systemName: "crown.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                        .offset(x: 52, y: -52)
                }
            }
            .frame(width: 110, height: 84)
            Text(nome).font(.caption.bold())
            Text(resolucao).font(.caption2).foregroundStyle(.secondary)
            Circle()
                .fill(online ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(ehServidor ? Color.accentColor : Color.clear, lineWidth: 2))
    }
}

struct DesenhoIMac: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(nsColor: .textBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary, lineWidth: 2))
                .frame(width: 96, height: 62)
            // pé do iMac
            Rectangle().fill(Color.secondary).frame(width: 6, height: 10)
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.secondary)
                .frame(width: 44, height: 5)
        }
    }
}

struct DesenhoMacBook: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(nsColor: .textBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary, lineWidth: 2))
                .frame(width: 84, height: 54)
            // base do notebook
            TrapezoidShape()
                .fill(Color.secondary.opacity(0.7))
                .frame(width: 104, height: 10)
        }
    }
}

struct DesenhoExterna: View {
    var body: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(nsColor: .textBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary, lineWidth: 2))
                .frame(width: 84, height: 54)
            Rectangle().fill(Color.secondary).frame(width: 6, height: 10)
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.secondary)
                .frame(width: 40, height: 5)
        }
    }
}

struct TrapezoidShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + 8, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - 8, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Editor de layout: arraste os Macs para organizar as telas.
struct LayoutEditorView: View {
    @ObservedObject var modelo: ModeloApp
    @State private var arrastando: String? = nil
    @State private var deslocamento: CGSize = .zero

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Arranjo das telas")
                .font(.title2.bold())
            Text("Arraste os Macs para a ordem física das telas. A ordem da esquerda para a direita define a cadeia do Deskflow.")
                .font(.caption).foregroundStyle(.secondary)

            ScrollView {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .frame(height: 420)
                    ForEach(modelo.config.maquinas) { m in
                        let pos = modelo.posicao(de: m.id)
                        DesenhoMac(tipo: tipoDe(m.id),
                                   nome: m.nome,
                                   resolucao: resolucaoDe(m.id),
                                   ehServidor: m.id == modelo.config.servidorID,
                                   online: modelo.estados[m.id]?.online ?? false)
                        .position(x: pos.x, y: pos.y)
                        .gesture(
                            DragGesture()
                                .onChanged { g in
                                    arrastando = m.id
                                    deslocamento = g.translation
                                }
                                .onEnded { g in
                                    modelo.mover(m.id, para: CGPoint(x: pos.x + g.translation.width,
                                                                     y: pos.y + g.translation.height))
                                    arrastando = nil
                                    deslocamento = .zero
                                }
                        )
                        .opacity(arrastando == m.id ? 0.85 : 1.0)
                        .zIndex(arrastando == m.id ? 10 : 1)
                    }
                    // Tela externa do Air (segunda tela)
                    DesenhoMac(tipo: "externa", nome: "Tela externa do Air",
                               resolucao: "1920 × 1080", ehServidor: false,
                               online: modelo.estados["air"]?.online ?? false)
                    .position(x: modelo.posicao(de: "air-externa").x,
                              y: modelo.posicao(de: "air-externa").y)
                    .gesture(
                        DragGesture()
                            .onChanged { _ in arrastando = "air-externa" }
                            .onEnded { g in
                                let p = modelo.posicao(de: "air-externa")
                                modelo.mover("air-externa", para: CGPoint(x: p.x + g.translation.width,
                                                                           y: p.y + g.translation.height))
                                arrastando = nil
                            }
                    )
                    .zIndex(arrastando == "air-externa" ? 10 : 1)
                }
                .padding(8)
            }
            .frame(height: 440)

            HStack {
                Button("Salvar ordem e aplicar") { modelo.salvarOrdem() }
                Button("Restaurar layout do Air") { modelo.restaurarLayout() }
                Spacer()
                Text("Ordem atual: \(modelo.ordemAtual().joined(separator: " → "))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    func tipoDe(_ id: String) -> String {
        switch id {
        case "imac": return "imac"
        default: return "macbook"
        }
    }

    func resolucaoDe(_ id: String) -> String {
        switch id {
        case "imac": return "5120 × 2880"
        case "air": return "2560 × 1664"
        case "neo": return "2408 × 1506"
        case "patrick": return "2560 × 1600"
        default: return ""
        }
    }
}
