import Foundation

/// Executa comandos via SSH e lê o estado das máquinas.
enum ServicoSSH {
    static func executar(host: String, comando: String, timeout: Int = 8) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        proc.arguments = [
            "-o", "ConnectTimeout=\(timeout)",
            "-o", "BatchMode=yes",
            "-o", "LogLevel=ERROR",
            host, comando,
        ]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
        } catch {
            return nil
        }
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else { return nil }
        let dados = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: dados, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Verifica se o Deskflow está rodando na máquina.
    static func deskflowRodando(host: String) -> Bool {
        executar(host: host, comando: "pgrep -x Deskflow >/dev/null && echo SIM || echo NAO") == "SIM"
    }

    /// Liga o Deskflow (o LaunchAgent já faz isso no login; aqui é o botão manual).
    static func ligar(host: String) {
        _ = executar(host: host, comando: "open -a Deskflow 2>/dev/null; true")
    }

    /// Desliga o Deskflow.
    static func desligar(host: String) {
        _ = executar(host: host, comando: "pkill -x Deskflow; pkill -x deskflow-core; true")
    }

    /// Abre o painel de Acessibilidade (permissão obrigatória do Deskflow).
    static func abrirAcessibilidade(host: String) {
        _ = executar(host: host,
                      comando: "open \"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility\" 2>/dev/null; true")
    }

    /// Restaura o arranjo de telas do Air usando o comando salvo do displayplacer.
    static func restaurarLayout(comando: String) -> Bool {
        guard !comando.isEmpty else { return false }
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", comando]
        do {
            try proc.run()
            proc.waitUntilExit()
            return proc.terminationStatus == 0
        } catch {
            return false
        }
    }

    /// Captura o comando de restauração atual (`displayplacer list`, última linha).
    static func capturarLayout() -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/displayplacer")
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
}
