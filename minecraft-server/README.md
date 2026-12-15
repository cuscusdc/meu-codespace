# CUSCUSDC Survival

Servidor de Minecraft Java Edition para a comunidade das lives, com foco em survival multiplayer, desempenho e administração simplificada.

![Minecraft](https://img.shields.io/badge/Minecraft-1.20.1-4C8C40?style=flat-square) ![Fabric](https://img.shields.io/badge/Loader-Fabric-DBD0B4?style=flat-square) ![Java](https://img.shields.io/badge/Java-21-E76F00?style=flat-square) ![GC](https://img.shields.io/badge/GC-Generational%20ZGC-52525B?style=flat-square)

## Configurações

| Configuração | Valor |
| --- | --- |
| Fabric Loader | 0.20.1 |
| Dificuldade | Hard |
| Jogadores | Até 10 |
| PvP | Liberado |
| KeepInventory | Desativado |
| Claims, economia e proteção de spawn | Desativados |
| Nether e End | Habilitados |
| Expulsão por inatividade | Desativada |
| Whitelist e RCON | Desativados |
| Distância de renderização | 8 chunks |
| Distância de simulação | 5 chunks |

## Instalação

Requisitos: Linux, Java 21 (Amazon Corretto) e os arquivos do servidor.

A partir da raiz do repositório:

```bash
cd minecraft-server
```

Leia e aceite o [EULA do Minecraft](https://www.minecraft.net/eula), definindo `eula=true` em `eula.txt`. Caso necessário, adicione mods compatíveis com Fabric 1.20.1 à pasta `mods/`.

```bash
./start.sh
```

## Administração

Execute os comandos abaixo dentro de `minecraft-server/`.

| Comando | Função |
| --- | --- |
| `./start.sh` | Inicia o servidor em segundo plano |
| `./stop.sh` | Encerra o servidor com segurança |
| `./restart.sh` | Reinicia o servidor |
| `./status.sh` | Exibe o status, recursos e endereço público, quando disponível |
| `./console.sh` | Acompanha os logs; Ctrl+C sai sem desligar o servidor |
| `./backup.sh` | Cria um backup manual |
| `./restore.sh list` | Lista os backups disponíveis |
| `./restore.sh <arquivo>` | Restaura um backup |
| `./update.sh` | Exibe informações sobre atualizações |

### Estrutura do projeto

```text
minecraft-server/
├── *.sh              # Scripts de administração e recuperação
├── server.properties # Configurações do servidor
├── eula.txt          # Aceitação do EULA
├── .gitignore
├── mods/             # Mods instalados
├── config/           # Configurações dos mods
├── world/            # Mundo e progresso
├── backups/          # Cópias de segurança
├── playit/           # Agente de acesso externo
└── logs/             # Registros do servidor
```

## Mods incluídos

| Mod | Versão | Função |
| --- | --- | --- |
| Fabric API | 0.92.13+1.20.1 | Biblioteca para mods Fabric |
| Lithium | 0.11.4 | Otimização da lógica do servidor |
| FerriteCore | 6.0.1 | Redução do consumo de memória |
| Krypton | 0.2.3 | Otimização de rede |
| LuckPerms | 5.4.102 | Gerenciamento de permissões |

Mods de gameplay adicionais devem ser instalados manualmente. Recursos como `/home`, `/tpa`, `/spawn`, `/back` e `/rtp` não são garantidos pela instalação base: dependem de mods e permissões adicionais. A integração com Discord não está implementada.

## Desempenho

O servidor utiliza Java 21 com Generational ZGC, voltado à redução das pausas de coleta de lixo.

```text
-XX:+UseZGC
-XX:+ZGenerational
```

Os scripts `start.sh` e `recovery.sh` ajustam o heap da JVM conforme a RAM disponível:

| RAM disponível | Heap inicial | Heap máximo |
| --- | --- | --- |
| Acima de 14 GB | 2 GB | 4 GB |
| Acima de 7 GB até 14 GB | 1536 MB | 3 GB |
| Até 7 GB | 1 GB | 2 GB |

As demais flags da JVM estão nos scripts de inicialização. O desempenho real depende da carga de jogadores, mods, geração de chunks e recursos da hospedagem.

## Acesso externo

### Playit.gg

O agente [Playit.gg](https://playit.gg/download/linux) permite disponibilizar um endereço público para os jogadores sem abrir portas diretamente.

Execute `./playit-setup.sh` e siga as instruções de configuração. Se for necessário instalar o agente manualmente, coloque o binário em `playit/playit` e execute:

```bash
chmod +x playit/playit
./start.sh
./status.sh
```

Compartilhe o endereço público exibido pelo agente após a configuração do túnel.

### Hospedagem

O GitHub Codespaces é destinado a testes e desenvolvimento; o encaminhamento público nativo não oferece acesso TCP direto para clientes Minecraft. Para hospedagem contínua, prefira uma VPS ou um servidor dedicado com acesso TCP à porta `25565`. Respeite os termos de uso da plataforma escolhida.

## Cargos e permissões

| Cargo | Prefixo | Acesso |
| --- | --- | --- |
| Jogador | `[Jogador]` | Permissões padrão |
| Moderador | `[Moderador]` | Moderação |
| Administrador | `[Administrador]` | Administração |

Herança: `administrador → moderador → jogador`.

Comandos do LuckPerms no console do servidor:

```text
lp user <nome> parent set jogador
lp user <nome> parent set moderador
lp user <nome> parent set administrador
lp user <nome> info
```

As permissões efetivas dependem da configuração dos grupos.

## Backups e recuperação

Os backups automáticos são realizados a cada hora, com retenção das últimas cinco cópias. Incluem mundo, mods, configurações, `eula.txt` e `server.properties`.

Para realizar um backup com o servidor desligado:

```bash
./stop.sh
./backup.sh
./start.sh
```

Para restaurar uma cópia, desligue o servidor, liste os backups com `./restore.sh list` e utilize `./restore.sh <arquivo>` antes de iniciá-lo novamente.

## Segurança

O AuthCore foi removido intencionalmente. Não reinstale o mod nem recrie suas configurações; os scripts de administração removem o JAR caso ele reapareça.

> **Atenção:** confirme o valor de `online-mode` em `server.properties`. A documentação anterior apresenta valores conflitantes. Para um servidor público sem mod de autenticação, recomenda-se `online-mode=true`, evitando que jogadores utilizem identidades sem validação oficial.

Nunca versione senhas, tokens ou chaves. Utilize o `.gitignore` e mantenha cópias de segurança fora da hospedagem. O servidor não realiza commits ou pushes automáticos.

## Solução de problemas

Verifique `./status.sh`, `./console.sh` e os registros em `logs/server.log` para diagnosticar falhas de inicialização ou conexão.

---

**CUSCUSDC Survival** · Survival • Comunidade & Live
