# XAccel Codec Server Installer

Script de instalacao automatizada para XAccel Codec Server em Ubuntu 18.04 LTS com NVIDIA GTX 1070.

## Requisitos

- Ubuntu 18.04 LTS
- NVIDIA GeForce GTX 1070 (ou compativel)
- Acesso root

## Arquivos Necessarios

Antes de executar o instalador, coloque os seguintes arquivos em `/root/`:

| Arquivo | Descricao | Download |
|---------|-----------|----------|
| `NVIDIA-Linux-x86_64-495.46.run` | Driver NVIDIA 495.46 | [NVIDIA](https://www.nvidia.com/Download/driverResults.aspx/186879/) |
| `xaccel-codec-4.3.22.sh` | Instalador XAccel 4.3.22 | Fornecido pelo fabricante |

## Instalacao

### 1. Baixar o script de instalacao

```bash
cd /root
wget https://raw.githubusercontent.com/tauelektronik/xaccel-server-installer/main/install-xaccel-server.sh
chmod +x install-xaccel-server.sh
```

### 2. Executar o instalador

**Menu interativo:**
```bash
./install-xaccel-server.sh
```

**Instalacao automatica completa:**
```bash
./install-xaccel-server.sh --auto
```

## Opcoes do Menu

1. **Instalacao COMPLETA** - Instala driver NVIDIA + XAccel
2. **Instalar apenas driver NVIDIA** - Somente o driver 495.46
3. **Instalar apenas XAccel** - Somente o XAccel (requer driver ja instalado)
4. **Verificar instalacao** - Testa se tudo esta funcionando
5. **Sair**

## Restaurar Configuracoes (Opcional)

Se voce tem um backup das configuracoes, pode restaura-las apos a instalacao:

### Baixar arquivos de backup

```bash
cd /root
wget https://raw.githubusercontent.com/tauelektronik/xaccel-server-installer/main/xaccel-conf-backup.tar.gz
wget https://raw.githubusercontent.com/tauelektronik/xaccel-server-installer/main/xaccel-database.sql
wget https://raw.githubusercontent.com/tauelektronik/xaccel-server-installer/main/restore-database.sh
chmod +x restore-database.sh
```

### Restaurar banco de dados e configuracoes

```bash
./restore-database.sh
```

## O que o script faz

1. Instala dependencias (gcc-7, dkms, linux-headers)
2. Remove drivers NVIDIA antigos
3. Instala driver NVIDIA 495.46 (compativel com NVENC 9.1+)
4. Faz backup do banco de dados existente (se houver)
5. Instala XAccel Codec 4.3.22
6. Configura blacklist do driver nouveau
7. Habilita XAccel no boot
8. Verifica se tudo esta funcionando

## Especificacoes Tecnicas

- **Driver NVIDIA:** 495.46
- **CUDA:** 11.5
- **NVENC API:** 9.1+
- **XAccel:** 4.3.22
- **Compilador:** gcc-7 (compativel com kernel 4.15)

## Troubleshooting

### Driver NVIDIA nao instala
- Verifique se os linux-headers estao instalados: `apt install linux-headers-$(uname -r)`
- Use gcc-7: `export CC=/usr/bin/gcc-7`

### NVENC nao funciona
- Verifique a versao do driver: `nvidia-smi`
- O driver deve ser 470+ para NVENC API 9.1

### XAccel nao inicia
- Verifique os logs: `cat /opt/xaccel-codec/log/error.log`
- Reinicie o servico: `systemctl restart xaccel-codec`

## Acesso ao Painel

Apos a instalacao, acesse o painel web em:
```
http://IP-DO-SERVIDOR:80
```

## Licenca

Este script e fornecido "como esta", sem garantias.
