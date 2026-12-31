import Foundation

/// Uma das máquinas da cadeia de telas.
struct Maquina: Identifiable, Codable, Hashable {
    let id: String            // nome Deskflow (ex.: "air")
    var nome: String          // rótulo amigável (ex.: "MacBook Air")
    var papel: String         // "servidor" ou "cliente"
    var ip: String            // IP Tailscale
    var usuario: String       // usuário do sistema
    var arquitetura: String  // arm64 / x86_64
    var macOS: String         // versão observada (ex.: "13.7.8")
    var ramGB: Int
    var versaoDeskflow: String
}

/// Estado observado de uma máquina (preenchido por SSH).
struct EstadoMaquina: Identifiable {
    let id: String
    var online: Bool = false
    var deskflowRodando: Bool = false
    var erro: String? = nil
}

/// Configuração persistida do app.
struct Configuracao: Codable {
    var maquinas: [Maquina]
    var servidorID: String
    var porta: Int
    var comandoLayout: String  // última linha de `displayplacer list` no Air
    var localID: String        // id da máquina onde este app está rodando
    var posicoes: [String: Posicao]  // posições no editor de layout (canvas 900x420)

    static var padrao: Configuracao {
        Configuracao(
            maquinas: [
                Maquina(id: "imac", nome: "iMac", papel: "cliente",
                        ip: "100.112.165.34", usuario: "larrythelobster",
                        arquitetura: "x86_64", macOS: "13.7.8", ramGB: 40,
                        versaoDeskflow: "1.22.0"),
                Maquina(id: "patrick", nome: "MacBook Pro", papel: "cliente",
                        ip: "100.112.233.116", usuario: "patrick",
                        arquitetura: "x86_64", macOS: "26.7.5", ramGB: 16,
                        versaoDeskflow: "1.27.0"),
                Maquina(id: "air", nome: "MacBook Air", papel: "servidor",
                        ip: "100.89.64.22", usuario: "luizfaria",
                        arquitetura: "arm64", macOS: "27.3.0", ramGB: 16,
                        versaoDeskflow: "1.27.0"),
                Maquina(id: "neo", nome: "MacBook (neo)", papel: "cliente",
                        ip: "100.72.252.72", usuario: "luizfaria",
                        arquitetura: "arm64", macOS: "27.3.1", ramGB: 8,
                        versaoDeskflow: "1.27.0"),
            ],
            servidorID: "air",
            porta: 24800,
            comandoLayout: "",
            localID: "air",
            posicoes: [
                "imac": Posicao(x: 0.12, y: 0.5),
                "patrick": Posicao(x: 0.32, y: 0.5),
                "air": Posicao(x: 0.52, y: 0.5),
                "neo": Posicao(x: 0.88, y: 0.5),
                "air-externa": Posicao(x: 0.68, y: 0.5),
            ]
        )
    }

    static var arquivo: URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/DeskflowSCA", isDirectory: true)
        return dir.appendingPathComponent("config.json")
    }

    func salvar() {
        try? FileManager.default.createDirectory(at: Self.arquivo.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? JSONEncoder().encode(self).write(to: Self.arquivo)
    }

    static func carregar() -> Configuracao {
        if let dados = try? Data(contentsOf: arquivo),
           let cfg = try? JSONDecoder().decode(Configuracao.self, from: dados) {
            return cfg
        }
        return .padrao
    }
}
