#!/bin/bash
#==============================================================================
# SCRIPT DE RESTAURACAO - XACCEL DATABASE
# Restaura banco de dados e configuracoes do XAccel
#==============================================================================

set -e

RED="\033[0;31m"
GREEN="\033[0;32m"
YELLOW="\033[1;33m"
BLUE="\033[0;34m"
NC="\033[0m"

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[AVISO]${NC} $1"; }
log_error() { echo -e "${RED}[ERRO]${NC} $1"; }

MYSQL_SOCKET="/opt/xaccel-codec/cache/mysql/mysql.sock"
MYSQL_BIN="/opt/xaccel-codec/bin/mysql"
DB_FILE="/root/xaccel-database.sql"
CONF_FILE="/root/xaccel-conf-backup.tar.gz"

# Verificar root
if [[ $EUID -ne 0 ]]; then
    log_error "Este script deve ser executado como root"
    exit 1
fi

# Verificar se XAccel esta instalado
if [[ ! -d /opt/xaccel-codec ]]; then
    log_error "XAccel nao esta instalado em /opt/xaccel-codec"
    exit 1
fi

# Obter senha do MySQL
get_mysql_password() {
    if [[ -f /opt/xaccel-codec/conf/gunicorn.conf ]]; then
        grep -o '"password": "[^"]*"' /opt/xaccel-codec/conf/gunicorn.conf | head -1 | cut -d'"' -f4
    else
        echo ""
    fi
}

MYSQL_PASS=$(get_mysql_password)

if [[ -z "$MYSQL_PASS" ]]; then
    log_error "Nao foi possivel obter a senha do MySQL"
    exit 1
fi

# Menu
echo "============================================="
echo "   RESTAURACAO XACCEL DATABASE"
echo "============================================="
echo
echo "Opcoes:"
echo "  1) Restaurar banco de dados (xaccel-database.sql)"
echo "  2) Restaurar configuracoes (xaccel-conf-backup.tar.gz)"
echo "  3) Restaurar TUDO (banco + conf)"
echo "  4) Sair"
echo
read -p "Escolha [1-4]: " choice

restore_database() {
    if [[ ! -f "$DB_FILE" ]]; then
        log_error "Arquivo nao encontrado: $DB_FILE"
        return 1
    fi

    log_info "Parando XAccel..."
    systemctl stop xaccel-codec 2>/dev/null || true
    sleep 3

    log_info "Iniciando MySQL temporariamente..."
    cd /opt/xaccel-codec
    bin/mysqld --no-defaults --user=mysql --datadir=data/ \
        --socket=$MYSQL_SOCKET \
        --port=4326 \
        --default-authentication-plugin=mysql_native_password &
    MYSQL_PID=$!
    sleep 5

    log_info "Restaurando banco de dados..."
    $MYSQL_BIN -S $MYSQL_SOCKET -u root -p"$MYSQL_PASS" xaccelcodec < "$DB_FILE"

    log_info "Parando MySQL temporario..."
    kill $MYSQL_PID 2>/dev/null || true
    sleep 2

    log_info "Iniciando XAccel..."
    systemctl start xaccel-codec
    sleep 5

    if systemctl is-active --quiet xaccel-codec; then
        log_success "Banco de dados restaurado com sucesso!"
    else
        log_warn "XAccel pode precisar de reinicializacao manual"
    fi
}

restore_conf() {
    if [[ ! -f "$CONF_FILE" ]]; then
        log_error "Arquivo nao encontrado: $CONF_FILE"
        return 1
    fi

    log_info "Parando XAccel..."
    systemctl stop xaccel-codec 2>/dev/null || true
    sleep 2

    log_info "Fazendo backup da configuracao atual..."
    if [[ -d /opt/xaccel-codec/conf ]]; then
        mv /opt/xaccel-codec/conf /opt/xaccel-codec/conf.old.$(date +%Y%m%d_%H%M%S)
    fi

    log_info "Restaurando configuracoes..."
    cd /opt/xaccel-codec
    tar -xzf "$CONF_FILE"

    log_info "Iniciando XAccel..."
    systemctl start xaccel-codec
    sleep 5

    if systemctl is-active --quiet xaccel-codec; then
        log_success "Configuracoes restauradas com sucesso!"
    else
        log_warn "XAccel pode precisar de reinicializacao manual"
    fi
}

case $choice in
    1)
        restore_database
        ;;
    2)
        restore_conf
        ;;
    3)
        restore_conf
        restore_database
        ;;
    4)
        exit 0
        ;;
    *)
        log_error "Opcao invalida"
        exit 1
        ;;
esac

echo
echo "============================================="
echo "Verificando status..."
echo "============================================="

if systemctl is-active --quiet xaccel-codec; then
    echo -e "${GREEN}XAccel: ATIVO${NC}"
else
    echo -e "${RED}XAccel: INATIVO${NC}"
fi

HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:80 2>/dev/null || echo "000")
if [[ "$HTTP_CODE" == "302" ]] || [[ "$HTTP_CODE" == "200" ]]; then
    echo -e "${GREEN}Web Panel: OK${NC}"
else
    echo -e "${YELLOW}Web Panel: HTTP $HTTP_CODE${NC}"
fi

echo
IP=$(hostname -I | awk '{print $1}')
echo "Acesse: http://$IP:80"
