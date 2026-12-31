import Foundation

/// Executa comandos via SSH e lê o estado das máquinas.
/// Usa o binário embutido no DeskflowSCA.app de cada máquina (sem depender do Deskflow.app).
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

    /// Caminho do binário Deskflow embutido na máquina remota.
    static func binarioRemoto(host: String) -> String? {
        if executar(host: host, comando: "test -x ~/Applications/DeskflowSCA.app/Contents/MacOS/deskflow-core && echo core") != nil {
            return "~/Applications/DeskflowSCA.app/Contents/MacOS/deskflow-core"
        }
        if executar(host: host, comando: "test -x ~/Applications/DeskflowSCA.app/Contents/MacOS/deskflow-client && echo client") != nil {
            return "~/Applications/DeskflowSCA.app/Contents/MacOS/deskflow-client"
        }
        return nil
    }

    /// Verifica se o Deskflow está rodando na máquina.
    static func deskflowRodando(host: String) -> Bool {
        executar(host: host, comando: "pgrep -x deskflow-core >/dev/null || pgrep -x deskflow-client >/dev/null") != nil
    }

    /// Liga o Deskflow na máquina (usa o binário embutido).
    static func ligar(host: String, modo: String) {
        guard let bin = binarioRemoto(host: host) else { return }
        let args = bin.hasSuffix("deskflow-client") ? "100.89.64.22" : modo
        _ = executar(host: host, comando: "nohup '\(bin)' \(args) >/tmp/deskflow-sca.log 2>&1 & sleep 1; true")
    }

    /// Desliga o Deskflow na máquina.
    static func desligar(host: String) {
        _ = executar(host: host, comando: "pkill -x deskflow-core; pkill -x deskflow-client; true")
    }

    /// Abre o painel de Acessibilidade (permissão obrigatória do Deskflow).
    static func abrirAcessibilidade(host: String) {
        _ = executar(host: host,
                      comando: "open \"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility\" 2>/dev/null; true")
    }

    /// Aplica um layout de teclado na máquina remota (habilita + ativa).
    static func aplicarLayout(host: String, layout: LayoutTeclado) {
        _ = executar(host: host, comando: """
            defaults write com.apple.HIToolbox AppleEnabledInputSources -array-add "{ InputSourceKind = \\"Keyboard Layout\\"; \\"KeyboardLayout ID\\" = \(layout.layoutID); \\"KeyboardLayout Name\\" = \\"\(layout.nome)\\"; }" 2>/dev/null; \
            defaults write com.apple.HIToolbox AppleCurrentKeyboardLayoutInputSourceID -string "\(layout.id)" 2>/dev/null; true
            """)
    }
}
