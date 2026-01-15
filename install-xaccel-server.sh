#\!/bin/bash
#==============================================================================
# SCRIPT DE INSTALACAO - XACCEL CODEC SERVER
# Ubuntu 18.04 LTS com NVIDIA GTX 1070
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

NVIDIA_DRIVER="NVIDIA-Linux-x86_64-495.46.run"
XACCEL_INSTALLER="xaccel-codec-4.3.22.sh"

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "Este script deve ser executado como root"
        exit 1
    fi
}

check_files() {
    log_info "Verificando arquivos necessarios..."
    
    if [[ \! -f "/root/$NVIDIA_DRIVER" ]]; then
        log_error "Arquivo nao encontrado: /root/$NVIDIA_DRIVER"
        exit 1
    fi
    
    if [[ \! -f "/root/$XACCEL_INSTALLER" ]]; then
        log_error "Arquivo nao encontrado: /root/$XACCEL_INSTALLER"
        exit 1
    fi
    
    log_success "Arquivos encontrados"
}

install_dependencies() {
    log_info "Atualizando sistema..."
    apt-get update -qq
    
    log_info "Instalando dependencias..."
    apt-get install -y -qq         build-essential         gcc-7         g++-7         dkms         linux-headers-$(uname -r)         pkg-config         curl         wget         net-tools         pciutils         > /dev/null 2>&1
    
    log_success "Dependencias instaladas"
}

remove_old_nvidia() {
    log_info "Removendo drivers NVIDIA antigos..."
    apt-get remove --purge -y nvidia-* 2>/dev/null || true
    apt-get autoremove -y 2>/dev/null || true
    
    if [[ -f /usr/bin/nvidia-uninstall ]]; then
        /usr/bin/nvidia-uninstall --silent 2>/dev/null || true
    fi
    
    log_success "Drivers antigos removidos"
}

install_nvidia_driver() {
    log_info "Instalando driver NVIDIA 495.46..."
    
    systemctl stop gdm 2>/dev/null || true
    systemctl stop lightdm 2>/dev/null || true
    
    chmod +x "/root/$NVIDIA_DRIVER"
    export CC=/usr/bin/gcc-7
    
    "/root/$NVIDIA_DRIVER" --silent --no-questions --ui=none 2>&1 | tee /var/log/nvidia-install.log
    
    if nvidia-smi > /dev/null 2>&1; then
        log_success "Driver NVIDIA instalado com sucesso"
        nvidia-smi --query-gpu=name,driver_version --format=csv,noheader
    else
        log_error "Falha na instalacao do driver NVIDIA"
        exit 1
    fi
}

backup_xaccel_data() {
    if [[ -d /opt/xaccel-codec/data ]]; then
        log_info "Fazendo backup do banco de dados..."
        BACKUP_DIR="/opt/xaccel-backup-$(date +%Y%m%d_%H%M%S)"
        mkdir -p "$BACKUP_DIR"
        cp -r /opt/xaccel-codec/data "$BACKUP_DIR/"
        cp -r /opt/xaccel-codec/conf "$BACKUP_DIR/" 2>/dev/null || true
        log_success "Backup criado em $BACKUP_DIR"
    fi
}

install_xaccel() {
    log_info "Parando XAccel (se estiver rodando)..."
    systemctl stop xaccel-codec 2>/dev/null || true
    sleep 2
    
    log_info "Instalando XAccel Codec..."
    chmod +x "/root/$XACCEL_INSTALLER"
    "/root/$XACCEL_INSTALLER" --install --silent 2>&1 | tee /var/log/xaccel-install.log
    
    sleep 5
    
    if systemctl is-active --quiet xaccel-codec; then
        log_success "XAccel instalado e rodando"
    else
        log_warn "XAccel instalado mas pode precisar de configuracao"
    fi
}

configure_system() {
    log_info "Configurando sistema..."
    
    if [[ \! -f /etc/modprobe.d/blacklist-nouveau.conf ]]; then
        echo "blacklist nouveau" > /etc/modprobe.d/blacklist-nouveau.conf
        echo "options nouveau modeset=0" >> /etc/modprobe.d/blacklist-nouveau.conf
        update-initramfs -u 2>/dev/null || true
    fi
    
    systemctl enable xaccel-codec 2>/dev/null || true
    log_success "Sistema configurado"
}

verify_installation() {
    echo
    echo "============================================="
    echo "       VERIFICACAO DA INSTALACAO"
    echo "============================================="
    echo
    
    echo -e "${BLUE}[GPU NVIDIA]${NC}"
    if nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader 2>/dev/null; then
        echo -e "${GREEN}OK - Driver funcionando${NC}"
    else
        echo -e "${RED}ERRO - Driver com problema${NC}"
    fi
    echo
    
    echo -e "${BLUE}[XACCEL CODEC]${NC}"
    if systemctl is-active --quiet xaccel-codec; then
        echo -e "${GREEN}OK - Servico ativo${NC}"
        
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:80 2>/dev/null || echo "000")
        if [[ "$HTTP_CODE" == "302" ]] || [[ "$HTTP_CODE" == "200" ]]; then
            echo -e "${GREEN}OK - Web panel acessivel${NC}"
        else
            echo -e "${YELLOW}AVISO - Web panel HTTP $HTTP_CODE${NC}"
        fi
    else
        echo -e "${RED}ERRO - Servico nao esta rodando${NC}"
    fi
    echo
    
    echo -e "${BLUE}[NVENC]${NC}"
    if grep -q "nvenc API version" /opt/xaccel-codec/log/error.log 2>/dev/null; then
        echo -e "${RED}ERRO - Problema com NVENC${NC}"
    else
        echo -e "${GREEN}OK - NVENC disponivel${NC}"
    fi
    
    echo
    echo "============================================="
    IP=$(hostname -I | awk "{print \}")
    echo "Acesse: http://$IP:80"
    echo "============================================="
}

show_menu() {
    clear
    echo "============================================="
    echo "   INSTALADOR XACCEL CODEC SERVER"
    echo "   Ubuntu 18.04 + NVIDIA GTX 1070"
    echo "============================================="
    echo
    echo "Arquivos necessarios em /root/:"
    echo "  - $NVIDIA_DRIVER"
    echo "  - $XACCEL_INSTALLER"
    echo
    echo "Opcoes:"
    echo "  1) Instalacao COMPLETA (driver + xaccel)"
    echo "  2) Instalar apenas driver NVIDIA"
    echo "  3) Instalar apenas XAccel"
    echo "  4) Verificar instalacao"
    echo "  5) Sair"
    echo
    read -p "Escolha [1-5]: " choice
    
    case $choice in
        1)
            check_root
            check_files
            install_dependencies
            remove_old_nvidia
            install_nvidia_driver
            backup_xaccel_data
            install_xaccel
            configure_system
            verify_installation
            ;;
        2)
            check_root
            [[ \! -f "/root/$NVIDIA_DRIVER" ]] && log_error "Driver nao encontrado" && exit 1
            install_dependencies
            remove_old_nvidia
            install_nvidia_driver
            configure_system
            log_success "Driver instalado. Reinicie o servidor."
            ;;
        3)
            check_root
            [[ \! -f "/root/$XACCEL_INSTALLER" ]] && log_error "XAccel nao encontrado" && exit 1
            backup_xaccel_data
            install_xaccel
            verify_installation
            ;;
        4)
            verify_installation
            ;;
        5)
            exit 0
            ;;
        *)
            log_error "Opcao invalida"
            exit 1
            ;;
    esac
}

# Execucao
if [[ "$1" == "--auto" ]]; then
    check_root
    check_files
    install_dependencies
    remove_old_nvidia
    install_nvidia_driver
    backup_xaccel_data
    install_xaccel
    configure_system
    verify_installation
else
    show_menu
fi
