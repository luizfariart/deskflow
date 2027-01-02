# Deskflow SCA

> Fork `luizfariart/deskflow` (upstream deskflow/deskflow) — mouse/teclado compartilhado entre os 4 Macs. App SwiftUI **DeskFlow Faria** (`apps/macos/DeskFlowFaria/`) junta Deskflow + displayplacer + CursorHighlight. Instalado em `~/Applications/DeskFlowFaria.app` (autocontido: core + Frameworks Qt + PlugIns + displayplacer + CursorHighlight embutidos).

## Topologia
- **Ordem física**: imac → patrick → air → tela externa do Air → neo. **Air = servidor** (porta 24800, TLS), demais = clientes.
- **Versões**: Air/neo 1.27.0 arm64; patrick 1.27.0 x86_64; **iMac 1.26.0 x86_64** (macOS 13.7.8; 1.27 exige 14+). Todos usam `deskflow-core`.
- **displayplacer** no Air (brew) trava a tela externa em `(1470,0)`; LaunchAgent `com.sca.displayplacer` (login/wake) + `com.sca.deskflow` nos 4 (autostart).
- **CursorHighlight**: anel amarelo ao segurar Ctrl (escuta `flagsChanged`, não keyDown). **U.S. International** nos 4 Macs.
- **Armadilhas**: servidor precisa das seções `[computer_*]` no Deskflow.conf; certificados TLS gerados via openssl + `trusted-servers`/`trusted-clients` (`v2:sha256:<hex>`); permissão de Acessibilidade é clique manual (SSH não abre GUI); LuLu nos 4 pode bloquear a 24800; iMac 2017 HD mecânico lento, use `pkill -9` para matar processos.

## Fix 31/12 — prompt de senha derrubava o Deskflow + mouse do iMac sumia

### Causa 1: prompt de senha (tela de login/bloqueio)
`checkAXPermissions()` em `src/lib/platform/OSXComputer.mm` rodava a cada 1s e **encerrava o `deskflow-core` na 1ª falha** de `AXIsProcessTrusted()`. Quando o sistema mostra a janela de senha, o event tap é desabilitado por timeout e a checagem de confiança falha momentaneamente → o processo morria e o mouse/teclado compartilhado parava.

### Causa 2: mouse sumido no cliente
`enable()` chama `hideCursor()` no cliente, mas o `handleCGInputEventSecondary` tinha um `return event` antecipado — o código que mostrava o cursor ao mover o mouse localmente era **código morto**. O cursor nunca reaparecia.

### Correções (commit `965a7d1`)
- `checkAXPermissions()`: só encerra após **5 falhas seguidas** (~5s); ao voltar a confiança, reativa o tap.
- `kCGEventTapDisabledByTimeout`: reativa o tap de imediato (o timer de 1s cuida do AX).
- `handleCGInputEventSecondary`: código morto restaurado — cursor reaparece ao mover o mouse localmente.
- **Vigia** `com.sca.deskflow-vigia` (LaunchAgent, a cada 30s, `scripts/vigia-deskflow.sh`): se o `deskflow-core` morrer, reinicia no modo certo (lê `servidorID`/`localID` do `config.json`).
- `ligar()` do app não duplica instância (`rodando()` antes de subir).

### Build e instalação
- Binários recompilados: **arm64** (Air/neo) e **x86_64** (iMac/Patrick) contra **Qt 6.9.3 universal** (aqtinstall) + OpenSSL 3.5.2 fonte x86_64. Frameworks Qt e PlugIns do app atualizados para 6.9.3 universal (o Qt 6.11.3 do app faltava o símbolo `QVariant(QString&&)` do 6.12.1).
- Backups do binário antigo: `deskflow-core.bak` em cada app.
- Validação: travar a tela do Air → core sobreviveu (mesmo PID); matar o core no neo → vigia reiniciou em ~30s; os 3 clientes conectam ao servidor do Air.

## Ponteiro duplicado (01/01/2027)

**Sintoma:** ao sair do Air, o cursor congelado ficava visível na tela externa — ponteiro duplicado no Air, Patrick e Neo.

**Causa:** `hideCursor()`/`showCursor()` em `src/lib/platform/OSXComputer.mm` só chamavam `CGDisplayHideCursor`/`CGDisplayShowCursor` em `m_displayID` (tela principal). Com a externa em `(1470,0)`, esconder só na principal não escondia o cursor na externa.

**Correção (commit `9f072cb`):** iterar todas as telas ativas via `CGGetActiveDisplayList` nas duas funções. Recompilado arm64 (`build-arm64`) e instalado no Air; cadeia `air → patrick → imac → patrick → air` validada.

**Pendente:** recompilar x86_64 (Patrick) e 1.22 (iMac) com o mesmo fix.

## Pendente
- [ ] Confirmar visualmente o cursor do iMac ao mover o mouse localmente.
- [ ] Push do commit `965a7d1` para o GitHub (fork `luizfariart/deskflow`).
- [ ] Recompilar Patrick (x86_64) e iMac (1.22.0) com o fix de cursor multi-tela (`9f072cb`).
