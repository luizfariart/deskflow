import Foundation

/// Acesso aos binários embutidos no app (deskflow-core / deskflow-client / displayplacer).
enum Binarios {
    /// Caminho do binário embutido no bundle do app.
    static func url(_ nome: String) -> URL? {
        Bundle.main.url(forResource: nome, withExtension: nil)
    }

    /// Binário do Deskflow embutido: "deskflow-core" (1.27) ou "deskflow-client" (1.22 no iMac).
    /// Fica em Contents/MacOS/ (como no Deskflow.app) para achar ../Frameworks.
    static var deskflow: URL? {
        guard let dir = Bundle.main.executableURL?.deletingLastPathComponent() else { return nil }
        for nome in ["deskflow-core", "deskflow-client"] {
            let url = dir.appendingPathComponent(nome)
            if FileManager.default.isExecutableFile(atPath: url.path) { return url }
        }
        return nil
    }

    static var displayplacer: URL? { url("displayplacer") }

    /// Executa um binário local e devolve a saída.
    @discardableResult
    static func executarLocal(_ url: URL, argumentos: [String] = []) -> String? {
        let proc = Process()
        proc.executableURL = url
        proc.arguments = argumentos
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do { try proc.run() } catch { return nil }
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else { return nil }
        return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Controle local do Deskflow (usa o binário embutido no app).
enum ServicoLocal {
    static func rodando() -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        proc.arguments = ["-x", "deskflow-core"]
        do { try proc.run() } catch { return false }
        proc.waitUntilExit()
        return proc.terminationStatus == 0
    }

    static func ligar(modo: String) {
        // Evita segunda instância: o deskflow-core avisa "already running" e sai.
        if rodando() { return }
        guard let bin = Binarios.deskflow else { return }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", "nohup '\(bin.path)' \(modo) >/tmp/deskflow-sca.log 2>&1 &"]
        try? proc.run()
    }

    static func desligar() {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", "pkill -x deskflow-core; pkill -x deskflow-client; true"]
        try? proc.run()
    }

    /// Restaura o arranjo de telas usando o displayplacer embutido.
    static func restaurarLayout(comando: String) -> Bool {
        guard let bin = Binarios.displayplacer, !comando.isEmpty else { return false }
        // O comando salvo usa o caminho do brew; troca pelo binário embutido.
        let comandoLocal = comando.replacingOccurrences(of: "/opt/homebrew/bin/displayplacer", with: bin.path)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", comandoLocal]
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }

    /// Captura o comando de restauração atual (última linha de `displayplacer list`).
    static func capturarLayout() -> String? {
        guard let bin = Binarios.displayplacer else { return nil }
        let proc = Process()
        proc.executableURL = bin
        proc.arguments = ["list"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do { try proc.run() } catch { return nil }
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else { return nil }
        let texto = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return texto.split(separator: "\n").last.map(String.init)
    }

    /// Aplica um layout de teclado localmente (habilita + ativa).
    static func aplicarLayout(_ layout: LayoutTeclado) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        proc.arguments = [
            "write", "com.apple.HIToolbox", "AppleEnabledInputSources",
            "-array-add",
            "{ InputSourceKind = \"Keyboard Layout\"; \"KeyboardLayout ID\" = \(layout.layoutID); \"KeyboardLayout Name\" = \"\(layout.nome)\"; }",
        ]
        try? proc.run()
        proc.waitUntilExit()
        let set = Process()
        set.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        set.arguments = ["write", "com.apple.HIToolbox", "AppleCurrentKeyboardLayoutInputSourceID",
                        "-string", layout.id]
        try? set.run()
        set.waitUntilExit()
    }
}
