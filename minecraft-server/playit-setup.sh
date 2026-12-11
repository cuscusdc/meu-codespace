#!/bin/bash
# playit-setup.sh - Baixa e configura o agente Playit.gg
# Execute este script para baixar o agente Playit.gg manualmente
# (o Playit.gg não oferece download direto automático via URL)

PLAYIT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/playit"
PLAYIT_BIN="$PLAYIT_DIR/playit"
PLAYIT_CONFIG="$PLAYIT_DIR/playit.yml"

mkdir -p "$PLAYIT_DIR"

echo "================================================"
echo "  Configuração do Agente Playit.gg"
echo "================================================"
echo ""
echo "O Playit.gg não oferece download direto de binário via URL."
echo "Você precisa baixar o agente manualmente:"
echo ""
echo "1. Acesse: https://playit.gg/download/linux"
echo "2. Faça login ou crie uma conta gratuita"
echo "3. Baixe o agente Linux (playit)"
echo "4. Coloque o arquivo baixado em: $PLAYIT_BIN"
echo "5. Torne-o executável: chmod +x $PLAYIT_BIN"
echo ""
echo "Após baixar o agente, execute:"
echo "  ./playit-setup.sh configure"
echo ""
echo "Para iniciar o servidor com Playit.gg:"
echo "  ./start.sh"
echo ""

if [ ! -f "$PLAYIT_BIN" ]; then
    echo "⚠️  Agente Playit.gg não encontrado em: $PLAYIT_BIN"
    echo "   Siga os passos acima para baixá-lo primeiro."
    exit 1
fi

echo "✅ Agente Playit.gg encontrado em: $PLAYIT_BIN"

# Configurar o playit.yml se não existir
if [ ! -f "$PLAYIT_CONFIG" ]; then
    echo ""
    echo "📝 Criando arquivo de configuração playit.yml..."
    cat > "$PLAYIT_CONFIG" << 'YAML'
# Configuração do Playit.gg para CUSCUSDC Survival
# Edite este arquivo com suas credenciais após o primeiro login

# O agente playit gera este arquivo automaticamente no primeiro login
# Não é necessário configurar manualmente antes do primeiro uso
YAML
    echo "✅ Arquivo playit.yml criado (estará vazio até o primeiro login)"
fi

echo ""
echo "🔑 Para autenticar no Playit.gg:"
echo "  1. Execute: ./start.sh (o servidor iniciará)"
echo "  2. Em outro terminal, execute o agente: ./playit/playit"
echo "  3. Siga as instruções no terminal para fazer login"
echo "  4. O agente exibirá um endereço público (ex: xyz.playit.gg)"
echo "  5. Compartilhe este endereço com seus jogadores"
