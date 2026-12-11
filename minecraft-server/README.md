# CUSCUSDC Survival - Servidor Minecraft Fabric

Servidor Minecraft Java Edition 1.20.1 com Fabric Loader, configurado para survival multiplayer da comunidade das lives.

## 📋 Visão Geral

| Configuração | Valor |
|-------------|-------|
| Versão | Minecraft 1.20.1 |
| Loader | Fabric Loader 0.20.1 |
| Java | 17 (necessário Java 21 para alguns mods) |
| Dificuldade | Hard |
| Jogadores máximos | 10 |
| PvP | Liberado em todo o mapa |
| Claims/Proteção | Nenhum |
| Economia | Nenhuma |
| KeepInventory | Desativado (mod de lápides recomendado) |
| Nether/End | Habilitados |
| Expulsão por inatividade | Desativada |
| Spawn | Natural, sem proteção |
| RCON | Desativado |
| Whitelist | Desativada |

## 📁 Estrutura de Pastas

```
minecraft-server/
├── start.sh              # Inicia o servidor
├── stop.sh               # Para o servidor graciosamente
├── restart.sh            # Reinicia o servidor
├── status.sh             # Verifica se o servidor está rodando
├── console.sh            # Acompanha os logs em tempo real
├── backup.sh             # Cria backup manual
├── restore.sh            # Restaura backup
├── update.sh             # Informações de atualização
├── backup-watcher.sh     # Backup automático a cada hora
├── server.properties     # Configurações do servidor
├── eula.txt              # Aceitação do EULA (deve ser true)
├── .gitignore            # Arquivos ignorados pelo git
├── mods/                 # Coloque seus mods aqui
├── config/               # Configurações dos mods
├── world/                # Mundo do servidor
├── backups/              # Backups automáticos
└── logs/                 # Logs do servidor
```

## 🚀 Início Rápido

1. **Aceite o EULA**: Edite `eula.txt` e altere `eula=false` para `eula=true`
2. **Instale seus mods**: Coloque seus arquivos `.jar` na pasta `mods/`
3. **Inicie o servidor**: `./start.sh`
4. **Acompanhe o console**: `./console.sh`
5. **Pare o servidor**: `./stop.sh`

## ⚙️ Scripts de Administração

| Script | Descrição |
|--------|-----------|
| `./start.sh` | Inicia o servidor em segundo plano com memória otimizada |
| `./stop.sh` | Para o servidor graciosamente (envia comando `stop`) |
| `./restart.sh` | Para e inicia o servidor novamente |
| `./status.sh` | Verifica se o servidor está rodando e mostra uso de recursos |
| `./console.sh` | Exibe logs em tempo real (Ctrl+C para sair, servidor continua) |
| `./backup.sh` | Cria backup do mundo, configs e mods |
| `./restore.sh <arquivo>` | Restaura um backup (use `list` para ver disponíveis) |
| `./update.sh` | Exibe informações sobre atualização de mods |

## 🔐 Autenticação (AuthCore)

O servidor usa o **AuthCore** para sistema de registro e login.

### Comandos de Autenticação

| Comando | Descrição |
|---------|-----------|
| `/register <senha>` | Registra uma nova conta |
| `/login <senha>` | Faz login na conta |
| `/logout` | Faz logout da conta |

### Recursos de Segurança

- ✅ Senhas armazenadas com hash **Argon2** (seguro)
- ✅ Proteção contra falsificação de identidade
- ✅ Bloqueio de movimento, interação e comandos antes da autenticação
- ✅ Contas administrativas protegidas (Safe Operators / limbo)
- ✅ Limite de 8 tentativas de login antes de bloqueio
- ✅ Bloqueio de conta após tentativas falhas
- ✅ Proteção IP por sessão
- ✅ Suporte a contas online e offline (incluindo SKlauncher)
- ✅ `online-mode=false` no server.properties

### Configuração

Edite `config/authcore/settings.conf` para ajustar:
- Idioma: `language=pt` (português brasileiro já configurado)
- Regras de senha em `config/authcore/password-rules.conf`
- Banco de dados: SQLite (arquivo `config/authcore/authCore-db.sqlite`)

## 👥 Cargos e Permissões (LuckPerms)

O servidor usa **LuckPerms 5.4.102** para gerenciamento de cargos.

### Cargos Configurados

| Cargo | Cor | Prefixo | Permissões |
|-------|-----|---------|------------|
| Jogador | Cinza (§7) | `[Jogador]` | Padrão, sem permissões de admin |
| Moderador | Azul (§9) | `[Moderador]` | Comandos de moderação |
| Administrador | Dourado (§6) | `[Administrador]` | Acesso completo (inclui op) |

### Herança de Permissões

```
administrador → moderador → jogador (padrão)
```

### Comandos LuckPerms (use no console do servidor)

```bash
# Criar cargos
lp creategroup jogador
lp creategroup moderador
lp creategroup administrador

# Definir herança
lp group jogador parent set default
lp group moderador parent add jogador
lp group administrador parent add moderador

# Definir prefixos com cores
lp group jogador meta setprefixowner &7[Jogador]
lp group moderador meta setprefixowner &9[Moderador]
lp group administrador meta setprefixowner &6[Administrador]

# Adicionar jogador a um cargo
lp user <nome> parent set jogador
lp user <nome> parent set moderador
lp user <nome> parent set administrador

# Verificar cargos de um jogador
lp user <nome> info
```

> ⚠️ Moderadores têm comandos de moderação mas **não** têm acesso irrestrito aos arquivos ou ao servidor. Jogadores comuns não têm permissões administrativas.

## 💬 Comandos dos Jogadores

Os seguintes comandos estão disponíveis para todos os jogadores:

| Comando | Descrição |
|---------|-----------|
| `/home` | Teletransporta para sua casa |
| `/sethome <nome>` | Define uma casa (ilimitadas) |
| `/delhome <nome>` | Remove uma casa |
| `/homes` | Lista suas casas |
| `/tpa <jogador>` | Solicita teletransporte para outro jogador |
| `/tpaccept` | Aceita solicitação de teletransporte |
| `/tpdeny` | Recusa solicitação de teletransporte |
| `/spawn` | Teletransporta para o spawn |
| `/back` | Retorna ao local anterior |
| `/rtp` | Teletransporte aleatório (Random Teleport) |
| `/msg <jogador> <mensagem>` | Mensagem privada |
| `/reply <mensagem>` | Responde a última mensagem privada |

### Configurações de Teletransporte

- ✅ Casas ilimitadas
- ⏱️ Espera de 5 segundos para teletransporte
- ⏱️ Intervalo de 60 segundos entre usos
- 🚫 Teletransporte cancelado se o jogador se movimentar durante a espera
- ❌ Sem bloqueios específicos de combate

> 📝 Estes comandos são fornecidos por mods de gameplay que **você deve instalar manualmente** na pasta `mods/`. O servidor vem com mods de otimização e administração apenas.

## 🎮 Mods Instalados

### Mods de Otimização (incluídos)

| Mod | Versão | Função |
|-----|--------|--------|
| Lithium | 0.11.4 | Otimização geral de servidor (TPS) |
| FerriteCore | 6.0.1 | Redução de uso de memória |
| Krypton | 0.2.3 | Otimização de rede |

### Mods de Administração (incluídos)

| Mod | Versão | Função |
|-----|--------|--------|
| Fabric API | 0.92.13+1.20.1 | API necessária para outros mods Fabric |
| LuckPerms | 5.4.102 | Cargos e permissões |
| AuthCore | 1.0.2 | Sistema de registro/login seguro |

### Mods para Instalar Manualmente

Coloque seus próprios mods na pasta `mods/`. Não instale mods de gameplay adicionais automaticamente.

### Compatibilidade Verificada

Todos os mods incluídos são compatíveis com **Fabric 1.20.1** e entre si.

⚠️ **Nota**: Alguns mods (AuthCore, Krypton) requerem Java 21. O servidor está configurado para usar Java 21 por padrão. Se você precisar forçar Java 17, remova AuthCore e Krypton da pasta mods/.

## 🌐 Integração com Discord

⚠️ **Limitação**: Nenhum mod de integração com Discord compatível com Fabric 1.20.1 + Fabric Loader 0.20.1 foi encontrado no Modrinth.

Os seguintes mods foram testados e são **incompatíveis**:
- Discord4Fabric: requer Fabric Loader 0.83.0+
- Discord-MC-Chat: requer Java 21+ e versões específicas do Minecraft

### Arquivo de Exemplo para Discord

Crie `config/discord-example.conf` com suas credenciais quando um mod compatível estiver disponível:

```hocon
# Exemplo - NÃO exponha seu token real
discord {
    token = "SEU_TOKEN_AQUI"
    channelId = "ID_DO_CANAL_DE_CHAT"
    announcementChannelId = "ID_DO_CANAL_DE_ANUNCIOS"
    enableChatBridge = true
    enableStartupNotification = true
    enableShutdownNotification = true
}
```

> 🔒 Nunca exponha o token do bot. Use variáveis de ambiente ou arquivos separados não versionados.

## 💾 Backups

### Backups Automáticos

- **Frequência**: A cada hora
- **Retenção**: Últimos 5 backups
- **Conteúdo**: Mundo, configurações, mods, eula.txt, server.properties

### Scripts de Backup

```bash
# Backup manual
./backup.sh

# Listar backups disponíveis
./restore.sh list

# Restaurar um backup específico
./restore.sh backup_20261211_023000.tar.gz
```

### Consistência do Mundo

Para consistência completa durante backups, pare o servidor antes:
```bash
./stop.sh
./backup.sh
./start.sh
```

## 🔌 Acesso Externo

## 🔌 Acesso Externo

### Opção 1: Playit.gg (Recomendado para testes)

O **Playit.gg** permite expor seu servidor local através de um endereço público, sem necessidade de port forwarding ou IP público.

**Configuração:**

```bash
# 1. Baixe o agente Playit.gg
./playit-setup.sh

# 2. Siga as instruções exibidas para baixar o agente manualmente
# 3. Inicie o servidor (o Playit será iniciado junto)
./start.sh

# 4. Verifique o endereço público
./status.sh
```

**Passos detalhados:**

1. Acesse https://playit.gg/download/linux
2. Faça login ou crie uma conta gratuita
3. Baixe o agente Linux (`playit`)
4. Coloque o arquivo em `minecraft-server/playit/playit`
5. Torne-o executável: `chmod +x minecraft-server/playit/playit`
6. Inicie o servidor: `./start.sh` (o Playit será iniciado automaticamente)
7. O agente exibirá um endereço público (ex: `seu-servidor.playit.gg`)
8. Compartilhe este endereço com seus jogadores

**Scripts integrados:**
- `./start.sh` — Inicia o servidor e o agente Playit.gg
- `./stop.sh` — Para o servidor e o agente Playit.gg
- `./status.sh` — Verifica o status de ambos e mostra o endereço público

⚠️ **Limitação:** O Playit.gg não oferece download direto de binário via URL. Você deve baixar o agente manualmente através do site.

### Limitações do GitHub Codespaces

GitHub Codespaces **não suporta portas TCP públicas** para Minecraft (porta 25565). As portas públicas do Codespaces são apenas para HTTP. Para que jogadores possam entrar diretamente pelo Minecraft usando um endereço público, você precisa:

1. Usar o **Playit.gg** (túnel que encerra a conexão através da rede do Playit), ou
2. Migrar para uma **VPS** com IP público

Não tente contornar esses limites com mecanismos artificiais. Respeite os termos de serviço do Codespaces.

### Opção 2: VPS ou Hospedagem Dedicada

Para produção, migre o servidor para uma VPS com IP público e porta TCP aberta (25565).

### Opção 3: Túnel (ngrok, cloudflare, etc.)

Não recomendado para produção. Pode violar os termos de serviço do Codespaces.

### Estrutura Portátil para Migração

Todos os arquivos do servidor estão em `minecraft-server/`. Para migrar para uma VPS:

```bash
# Compactar
tar -czf minecraft-server.tar.gz minecraft-server/

# Transferir para a VPS
scp minecraft-server.tar.gz usuario@vps:/

# Extrair e configurar na VPS
tar -xzf minecraft-server.tar.gz
cd minecraft-server
./start.sh
```

## 🎨 Identidade Visual

### MOTD (Mensagem do Dia)

```
✦ CUSCUSDC SURVIVAL ✦
Survival • Comunidade & Live
```

Cores utilizadas: dourado, verde, cinza e branco.

### Configuração

Editado em `server.properties`:
```
motd=✦ CUSCUSDC SURVIVAL ✦\nSurvival • Comunidade & Live
```

Mensagens de boas-vindas, autenticação e avisos administrativos são configuradas em:
- `config/authcore/messages.conf` (mensagens de auth)
- `config/luckperms/` (mensagens de cargos)

## 🔒 Segurança

| Configuração | Valor |
|-------------|-------|
| RCON | Desativado |
| Whitelist | Desativada |
| online-mode | false (permite contas offline) |
| Spawn protection | 0 (sem proteção) |
| Credenciais expostas | Não |
| Commits automáticos | Não |

### Boas Práticas

- Altere `eula.txt` apenas após ler e aceitar o EULA da Mojang
- Não compartilhe o token do bot do Discord
- Não commite arquivos com senhas ou chaves
- Use o `.gitignore` fornecido
- O servidor não aceita commits ou pushes automáticos

## ⚡ Desempenho

### Parâmetros JVM (Java 17/21)

```bash
-Xms2G -Xmx4G
-XX:+UseG1GC
-XX:+ParallelRefProcEnabled
-XX:MaxGCPauseMillis=200
-XX:+UnlockExperimentalVMOptions
-XX:+DisableExplicitGC
-XX:+AlwaysTenure
-XX:TargetSurvivorRatio=90
-XX:MaxTenuringThreshold=15
-XX:G1MixedGCCountTarget=8
-XX:G1MixedGCLiveThresholdPercent=90
-XX:G1RSetUpdatingPauseTimePercent=5
-XX:SurvivorRatio=32
-XX:+PerfDisableSharedMem
-XX:MaxMetaspaceSize=256M
-XX:+UseStringDeduplication
```

### Distâncias

| Configuração | Valor |
|-------------|-------|
| View-distance | 8 |
| Simulation-distance | 5 |

### Recursos Detectados

- CPU: 4 cores
- RAM: 15 GB
- Configuração otimizada para ~20 TPS

## 📞 Suporte

Para problemas, verifique os logs em `logs/server.log` antes de solicitar suporte.

---

**CUSCUSDC Survival** - Survival • Comunidade & Live
