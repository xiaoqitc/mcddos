#!/bin/bash
# ============================================================================
# UDP 测试工具增强版完整安装脚本 - CentOS 7.2
# 从纯净系统开始，自动安装所有依赖（带可视化进度面板）
# ============================================================================

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# 全局变量
INSTALL_DIR="/opt/udp_test_api"
TOTAL_STEPS=15
CURRENT_STEP=0
CHECKS_PASSED=0
CHECKS_FAILED=0

# 进度条函数
print_progress() {
    local progress=$1
    local bar_length=50
    local filled_length=$((progress * bar_length / 100))
    local empty_length=$((bar_length - filled_length))
    
    printf "\r[${GREEN}%3d%%${NC}] ["  "$progress"
    printf "${GREEN}%*s${NC}" "$filled_length" | tr ' ' '='
    printf "%*s" "$empty_length" | tr ' ' '-'
    printf "]"
}

# 显示标题框
print_header() {
    clear
    echo ""
    echo "${CYAN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo "${CYAN}║${NC}  ${MAGENTA}UDP 网络性能测试工具 - 增强版安装程序${NC}                        ${CYAN}║${NC}"
    echo "${CYAN}╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

# 显示检查项
check_item() {
    local name=$1
    local status=$2
    local message=$3
    
    if [[ "$status" == "PASS" ]]; then
        echo -e "  ${GREEN}[✓]${NC} $name - ${message}"
        ((CHECKS_PASSED++))
    elif [[ "$status" == "FAIL" ]]; then
        echo -e "  ${RED}[✗]${NC} $name - ${message}"
        ((CHECKS_FAILED++))
    elif [[ "$status" == "WARN" ]]; then
        echo -e "  ${YELLOW}[!]${NC} $name - ${message}"
    else
        echo -e "  ${BLUE}[?]${NC} $name - ${message}"
    fi
}

# 打印信息
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 显示步骤标题
print_step() {
    ((CURRENT_STEP++))
    local step_num=$CURRENT_STEP
    local step_name=$1
    local progress=$((step_num * 100 / TOTAL_STEPS))
    
    echo ""
    echo "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${MAGENTA}[步骤 ${step_num}/${TOTAL_STEPS}]${NC} $step_name"
    print_progress $progress
    echo ""
}

# 检查root权限
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_error "此脚本需要root权限运行"
        print_info "请使用: sudo $0"
        exit 1
    fi
    return 0
}

# 环境检查面板
environment_check() {
    print_header
    echo "${CYAN}┌─────────────────────────────────────────────────────────────┐${NC}"
    echo "${CYAN}│${NC}  ${MAGENTA}系统环境检查${NC}                                                ${CYAN}│${NC}"
    echo "${CYAN}└─────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    CHECKS_PASSED=0
    CHECKS_FAILED=0
    
    # 检查操作系统
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
        check_item "操作系统" "PASS" "$OS $OS_VERSION"
    else
        check_item "操作系统" "FAIL" "无法检测"
        exit 1
    fi
    
    # 检查内核版本
    KERNEL_VERSION=$(uname -r)
    check_item "内核版本" "PASS" "$KERNEL_VERSION"
    
    # 检查CPU核心数
    CPU_CORES=$(nproc)
    check_item "CPU核心数" "PASS" "$CPU_CORES 核心"
    
    # 检查内存
    TOTAL_MEM=$(free -m | awk '/Mem:/ {print $2}')
    check_item "总内存" "PASS" "${TOTAL_MEM} MB"
    
    # 检查磁盘空间
    DISK_FREE=$(df -m / | awk 'NR==2 {print $4}')
    if [[ $DISK_FREE -gt 2048 ]]; then
        check_item "磁盘空间" "PASS" "${DISK_FREE} MB 可用"
    else
        check_item "磁盘空间" "WARN" "${DISK_FREE} MB 可用（建议至少2GB）"
    fi
    
    # 检查网络连接
    if ping -c 1 -W 3 8.8.8.8 &>/dev/null; then
        check_item "网络连接" "PASS" "外网可访问"
    else
        check_item "网络连接" "FAIL" "无法访问外网"
    fi
    
    # 检查Python3
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
        check_item "Python3" "PASS" "已安装 $PYTHON_VERSION"
    else
        check_item "Python3" "WARN" "未安装，将自动安装"
    fi
    
    # 检查GCC
    if command -v gcc &> /dev/null; then
        GCC_VERSION=$(gcc --version | head -n1 | awk '{print $3}')
        check_item "GCC编译器" "PASS" "已安装 $GCC_VERSION"
    else
        check_item "GCC编译器" "WARN" "未安装，将自动安装"
    fi
    
    # 检查Make
    if command -v make &> /dev/null; then
        check_item "Make工具" "PASS" "已安装"
    else
        check_item "Make工具" "WARN" "未安装，将自动安装"
    fi
    
    # 检查端口5000
    if netstat -tuln 2>/dev/null | grep -q ":5000 "; then
        check_item "端口5000" "WARN" "已被占用"
    else
        check_item "端口5000" "PASS" "可用"
    fi
    
    echo ""
    echo "${CYAN}─────────────────────────────────────────────────────────────${NC}"
    echo -e "检查结果: ${GREEN}通过 $CHECKS_PASSED${NC} ${YELLOW}警告 $(($CHECKS_PASSED + $CHECKS_FAILED - $CHECKS_PASSED))${NC} ${RED}失败 $CHECKS_FAILED${NC}"
    echo "${CYAN}─────────────────────────────────────────────────────────────${NC}"
    echo ""
    
    if [[ $CHECKS_FAILED -gt 0 ]]; then
        print_error "存在关键问题，请修复后重试"
        exit 1
    fi
    
    read -p "按 Enter 键继续安装..."
}

# 检测操作系统
detect_os() {
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
        print_success "检测到系统: $OS $OS_VERSION"
        
        if [[ "$OS" != "centos" && "$OS" != "rhel" ]]; then
            print_warning "此脚本主要为CentOS 7.x设计，但会尝试继续安装"
        fi
    else
        print_error "无法检测操作系统"
        exit 1
    fi
}

# 配置系统
configure_system() {
    print_info "设置时区为 Asia/Shanghai..."
    if timedatectl set-timezone Asia/Shanghai 2>/dev/null; then
        print_success "时区设置完成"
    else
        print_warning "时区设置失败，继续安装"
    fi
    
    print_info "临时禁用SELinux..."
    if setenforce 0 2>/dev/null; then
        print_success "SELinux已禁用"
    else
        print_warning "SELinux禁用失败，继续安装"
    fi
    
    print_info "优化系统网络参数..."
    if cat >> /etc/sysctl.conf << 'EOF'
# UDP测试工具优化
net.core.rmem_max = 134217728
net.core.wmem_max = 134217728
net.ipv4.udp_mem = 1024 87380 67108864
net.core.netdev_max_backlog = 5000
net.ipv4.ip_local_port_range = 10000 65535
EOF
    then
        print_success "系统参数配置完成"
        sysctl -p >/dev/null 2>&1 || true
    else
        print_error "系统参数配置失败"
        return 1
    fi
    
    return 0
}

# 配置YUM源
configure_repos() {
    print_info "备份原有YUM源..."
    if [[ -d /etc/yum.repos.d ]]; then
        mkdir -p /etc/yum.repos.d/backup
        cp /etc/yum.repos.d/*.repo /etc/yum.repos.d/backup/ 2>/dev/null || true
        print_success "备份完成"
    fi
    
    print_info "配置阿里云镜像源..."
    if cat > /etc/yum.repos.d/CentOS-Base.repo << 'EOF'
[base]
name=CentOS-$releasever - Base - mirrors.aliyun.com
baseurl=http://mirrors.aliyun.com/centos/$releasever/os/$basearch/
gpgcheck=1
gpgkey=http://mirrors.aliyun.com/centos/RPM-GPG-KEY-CentOS-7

[updates]
name=CentOS-$releasever - Updates - mirrors.aliyun.com
baseurl=http://mirrors.aliyun.com/centos/$releasever/updates/$basearch/
gpgcheck=1
gpgkey=http://mirrors.aliyun.com/centos/RPM-GPG-KEY-CentOS-7

[extras]
name=CentOS-$releasever - Extras - mirrors.aliyun.com
baseurl=http://mirrors.aliyun.com/centos/$releasever/extras/$basearch/
gpgcheck=1
gpgkey=http://mirrors.aliyun.com/centos/RPM-GPG-KEY-CentOS-7

[epel]
name=Extra Packages for Enterprise Linux 7 - $basearch
baseurl=http://mirrors.aliyun.com/epel/7/$basearch
enabled=1
gpgcheck=0
EOF
    then
        print_success "YUM源配置完成"
    else
        print_error "YUM源配置失败"
        return 1
    fi
    
    print_info "清理YUM缓存..."
    yum clean all >/dev/null 2>&1 || true
    
    print_info "重建YUM缓存..."
    if yum makecache >/dev/null 2>&1; then
        print_success "YUM缓存重建完成"
    else
        print_warning "YUM缓存重建失败，继续安装"
    fi
    
    return 0
}

# 安装基础工具
install_base_tools() {
    print_info "安装基础工具..."
    
    yum install -y wget curl vim net-tools telnet lsof htop \
        gcc gcc-c++ make automake autoconf \
        openssl-devel zlib-devel libffi-devel \
        bzip2-devel readline-devel sqlite-devel \
        tk-devel gdbm-devel db4-devel libpcap-devel \
        ncurses-devel xz-devel git
    
    print_success "基础工具安装完成"
}

# 从源码编译安装Python 3.8
install_python_from_source() {
    print_info "检查Python版本..."
    
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
        print_success "Python3已安装: $PYTHON_VERSION"
        return 0
    fi
    
    print_info "从源码编译安装Python 3.8..."
    print_warning "这可能需要5-15分钟，请耐心等待"
    
    cd /tmp
    
    # 下载Python 3.8
    print_info "下载Python 3.8源码（约25MB）..."
    wget -q --timeout=60 --tries=3 --show-progress https://www.python.org/ftp/python/3.8.18/Python-3.8.18.tgz 2>&1 | grep --line-buffered -E "[0-9]+%" | sed -e "s,\([0-9][0-9]*\).*,\1\n," | while read line; do printf "\r下载进度: [%3d%%]" "$line"; done
    echo ""
    
    if [[ ! -f Python-3.8.18.tgz ]]; then
        print_error "Python源码下载失败，尝试备用方案..."
        wget -q --timeout=60 --tries=3 https://cdn.openbsd.org/pub/OpenBSD/distfiles/python3/Python-3.8.18.tgz 2>&1 || \
        wget -q --timeout=60 --tries=3 https://ftp.gnu.org/gnu/python/Python-3.8.18.tgz 2>&1 || {
            print_error "无法下载Python源码，请检查网络连接"
            return 1
        }
    fi
    
    print_success "Python源码下载完成"
    
    # 解压
    print_info "解压源码..."
    if tar -xzf Python-3.8.18.tgz; then
        print_success "解压完成"
    else
        print_error "解压失败"
        return 1
    fi
    
    cd Python-3.8.18
    
    # 编译安装
    print_info "配置编译选项..."
    if ./configure --prefix=/usr/local --enable-optimizations --enable-shared >/dev/null 2>&1; then
        print_success "配置完成"
    else
        print_error "配置失败"
        return 1
    fi
    
    print_info "编译Python（这可能需要5-10分钟）..."
    if make -j$(nproc) >/dev/null 2>&1; then
        print_success "编译完成"
    else
        print_error "编译失败"
        return 1
    fi
    
    print_info "安装Python..."
    if make altinstall >/dev/null 2>&1; then
        print_success "安装完成"
    else
        print_error "安装失败"
        return 1
    fi
    
    # 创建软链接
    print_info "创建软链接..."
    ln -sf /usr/local/bin/python3.8 /usr/bin/python3
    ln -sf /usr/local/bin/pip3.8 /usr/bin/pip3
    
    # 配置动态库路径
    print_info "配置动态库路径..."
    echo "/usr/local/lib" > /etc/ld.so.conf.d/python3.conf
    ldconfig
    
    print_success "Python 3.8安装完成"
    
    # 验证安装
    if python3 --version >/dev/null 2>&1; then
        PYTHON_VERSION=$(python3 --version 2>&1)
        print_success "Python安装验证成功: $PYTHON_VERSION"
    else
        print_error "Python安装验证失败"
        return 1
    fi
    
    cd /tmp
    rm -rf Python-3.8.18*
    
    return 0
}

# 升级pip
upgrade_pip() {
    print_info "升级pip..."
    python3 -m pip install --upgrade pip setuptools wheel -i https://pypi.tuna.tsinghua.edu.cn/simple
    print_success "pip升级完成"
}

# 安装Python依赖
install_python_dependencies() {
    print_info "安装Python依赖..."
    
    python3 -m pip install flask -i https://pypi.tuna.tsinghua.edu.cn/simple
    
    print_success "Python依赖安装完成"
}

# 创建安装目录
create_directory() {
    INSTALL_DIR="/opt/udp_test_api"
    
    print_info "创建安装目录: $INSTALL_DIR"
    
    mkdir -p $INSTALL_DIR
    mkdir -p $INSTALL_DIR/logs
    mkdir -p $INSTALL_DIR/data
    mkdir -p $INSTALL_DIR/backup
    
    print_success "目录创建完成"
}

# 部署主程序
deploy_application() {
    print_info "部署主程序..."
    
    # 这里应该是上传的程序文件
    # 实际使用时，用户需要先上传 udp_stress_test_advanced.py
    
    if [[ -f "$(dirname "$0")/udp_stress_test_advanced.py" ]]; then
        cp "$(dirname "$0")/udp_stress_test_advanced.py" $INSTALL_DIR/
        chmod +x $INSTALL_DIR/udp_stress_test_advanced.py
        print_success "主程序部署完成"
    else
        print_warning "未找到主程序文件，请手动上传到 $INSTALL_DIR/"
    fi
    
    # 创建初始密钥文件
    if [[ ! -f $INSTALL_DIR/keys.json ]]; then
        cat > $INSTALL_DIR/keys.json << 'EOF'
{}
EOF
        print_success "密钥文件创建完成"
    fi
}

# 创建systemd服务
create_systemd_service() {
    print_info "创建systemd服务..."
    
    cat > /etc/systemd/system/udp-test-api.service << 'EOF'
[Unit]
Description=UDP Stress Test API Service (Advanced)
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/udp_test_api
Environment="PYTHONUNBUFFERED=1"
ExecStart=/usr/bin/python3 /opt/udp_test_api/udp_stress_test_advanced.py --host 0.0.0.0 --port 5000
Restart=always
RestartSec=10
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=udp-test-api
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF
    
    systemctl daemon-reload
    print_success "systemd服务创建完成"
}

# 配置防火墙
configure_firewall() {
    print_info "配置防火墙..."
    
    if systemctl is-active --quiet firewalld; then
        firewall-cmd --permanent --add-port=5000/tcp
        firewall-cmd --reload
        print_success "防火墙规则已更新"
    else
        print_warning "firewalld未运行，跳过防火墙配置"
    fi
}

# 创建管理工具
create_admin_tool() {
    print_info "创建密钥管理工具..."
    
    cat > $INSTALL_DIR/manage_keys.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
密钥管理工具
"""

import json
import sys
import os
from datetime import datetime

KEYS_FILE = "/opt/udp_test_api/keys.json"

class KeyManager:
    def __init__(self):
        self.keys = {}
        self.load_keys()
    
    def load_keys(self):
        try:
            if os.path.exists(KEYS_FILE):
                with open(KEYS_FILE, 'r', encoding='utf-8') as f:
                    self.keys = json.load(f)
        except Exception as e:
            print(f"加载密钥失败: {e}")
            self.keys = {}
    
    def save_keys(self):
        try:
            with open(KEYS_FILE, 'w', encoding='utf-8') as f:
                json.dump(self.keys, f, indent=2, ensure_ascii=False)
            return True
        except Exception as e:
            print(f"保存密钥失败: {e}")
            return False
    
    def add_key(self, api_key, balance, max_rate=100000, description=""):
        if api_key in self.keys:
            return False, "密钥已存在"
        
        self.keys[api_key] = {
            'balance': float(balance),
            'max_rate': int(max_rate),
            'description': description,
            'created_at': datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
            'total_packets': 0,
            'total_bytes': 0,
            'total_tests': 0
        }
        
        if self.save_keys():
            return True, "密钥添加成功"
        return False, "保存密钥失败"
    
    def remove_key(self, api_key):
        if api_key not in self.keys:
            return False, "密钥不存在"
        
        del self.keys[api_key]
        if self.save_keys():
            return True, "密钥删除成功"
        return False, "删除密钥失败"
    
    def recharge(self, api_key, amount):
        if api_key not in self.keys:
            return False, "密钥不存在"
        
        self.keys[api_key]['balance'] += float(amount)
        if self.save_keys():
            return True, f"充值成功，当前余额: {self.keys[api_key]['balance']}"
        return False, "充值失败"
    
    def list_keys(self):
        return self.keys
    
    def get_balance(self, api_key):
        if api_key not in self.keys:
            return False, "密钥不存在"
        return True, self.keys[api_key]['balance']

def main():
    if len(sys.argv) < 2:
        print("密钥管理工具")
        print("用法:")
        print("  添加密钥: python3 manage_keys.py add <api_key> <balance> [max_rate] [description]")
        print("  删除密钥: python3 manage_keys.py remove <api_key>")
        print("  充值:     python3 manage_keys.py recharge <api_key> <amount>")
        print("  列出密钥: python3 manage_keys.py list")
        print("  查询余额: python3 manage_keys.py balance <api_key>")
        sys.exit(1)
    
    manager = KeyManager()
    command = sys.argv[1]
    
    if command == "add":
        if len(sys.argv) < 4:
            print("用法: python3 manage_keys.py add <api_key> <balance> [max_rate] [description]")
            sys.exit(1)
        
        api_key = sys.argv[2]
        balance = sys.argv[3]
        max_rate = sys.argv[4] if len(sys.argv) > 4 else 100000
        description = sys.argv[5] if len(sys.argv) > 5 else ""
        
        success, message = manager.add_key(api_key, balance, max_rate, description)
        if success:
            print(f"✅ {message}")
        else:
            print(f"❌ {message}")
    
    elif command == "remove":
        if len(sys.argv) < 3:
            print("用法: python3 manage_keys.py remove <api_key>")
            sys.exit(1)
        
        api_key = sys.argv[2]
        success, message = manager.remove_key(api_key)
        if success:
            print(f"✅ {message}")
        else:
            print(f"❌ {message}")
    
    elif command == "recharge":
        if len(sys.argv) < 4:
            print("用法: python3 manage_keys.py recharge <api_key> <amount>")
            sys.exit(1)
        
        api_key = sys.argv[2]
        amount = sys.argv[3]
        success, message = manager.recharge(api_key, amount)
        if success:
            print(f"✅ {message}")
        else:
            print(f"❌ {message}")
    
    elif command == "list":
        keys = manager.list_keys()
        if not keys:
            print("没有密钥")
        else:
            print("密钥列表:")
            print("-" * 80)
            for k, v in keys.items():
                print(f"密钥: {k}")
                print(f"  余额: {v['balance']}")
                print(f"  最大速率: {v['max_rate']}")
                print(f"  描述: {v['description']}")
                print(f"  创建时间: {v['created_at']}")
                print(f"  总发送包数: {v['total_packets']}")
                print(f"  总发送字节数: {v['total_bytes']}")
                print(f"  总测试次数: {v['total_tests']}")
                print("-" * 80)
    
    elif command == "balance":
        if len(sys.argv) < 3:
            print("用法: python3 manage_keys.py balance <api_key>")
            sys.exit(1)
        
        api_key = sys.argv[2]
        success, balance = manager.get_balance(api_key)
        if success:
            print(f"余额: {balance}")
        else:
            print(f"❌ {balance}")
    
    else:
        print(f"未知命令: {command}")

if __name__ == "__main__":
    main()
EOF
    
    chmod +x $INSTALL_DIR/manage_keys.py
    
    # 创建快捷命令
    cat > /usr/local/bin/udp-key-manager << 'EOF'
#!/bin/bash
cd /opt/udp_test_api
python3 manage_keys.py "$@"
EOF
    
    chmod +x /usr/local/bin/udp-key-manager
    
    print_success "管理工具创建完成"
}

# 创建卸载脚本
create_uninstall_script() {
    print_info "创建卸载脚本..."
    
    cat > $INSTALL_DIR/uninstall.sh << 'EOF'
#!/bin/bash
echo "正在卸载 UDP 测试工具..."

# 确认
read -p "确认卸载? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "取消卸载"
    exit 0
fi

# 停止服务
systemctl stop udp-test-api 2>/dev/null || true
systemctl disable udp-test-api 2>/dev/null || true

# 删除服务
rm -f /etc/systemd/system/udp-test-api.service
systemctl daemon-reload

# 删除目录
rm -rf /opt/udp_test_api

# 删除快捷命令
rm -f /usr/local/bin/udp-key-manager

# 删除防火墙规则
if systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --remove-port=5000/tcp 2>/dev/null || true
    firewall-cmd --reload 2>/dev/null || true
fi

echo "卸载完成"
EOF
    
    chmod +x $INSTALL_DIR/uninstall.sh
    print_success "卸载脚本创建完成"
}

# 启动服务
start_service() {
    print_info "启动服务..."
    
    # 检查主程序是否存在
    if [[ ! -f $INSTALL_DIR/udp_stress_test_advanced.py ]]; then
        print_warning "主程序不存在，无法启动服务"
        print_info "请先上传 udp_stress_test_advanced.py 到 $INSTALL_DIR/"
        print_info "然后执行: systemctl start udp-test-api"
        return
    fi
    
    systemctl enable udp-test-api
    systemctl start udp-test-api
    
    sleep 2
    
    if systemctl is-active --quiet udp-test-api; then
        print_success "服务启动成功"
    else
        print_error "服务启动失败"
        systemctl status udp-test-api
    fi
}

# 显示使用说明
show_usage() {
    local server_ip=$(hostname -I | awk '{print $1}')
    
    echo ""
    echo "============================================================================"
    echo "安装完成！"
    echo "============================================================================"
    echo ""
    echo "【服务管理】"
    echo "  查看状态: systemctl status udp-test-api"
    echo "  启动服务: systemctl start udp-test-api"
    echo "  停止服务: systemctl stop udp-test-api"
    echo "  重启服务: systemctl restart udp-test-api"
    echo "  查看日志: journalctl -u udp-test-api -f"
    echo ""
    echo "【密钥管理】"
    echo "  添加密钥: udp-key-manager add <api_key> <balance> [max_rate] [description]"
    echo "  删除密钥: udp-key-manager remove <api_key>"
    echo "  充值:     udp-key-manager recharge <api_key> <amount>"
    echo "  列出密钥: udp-key-manager list"
    echo "  查询余额: udp-key-manager balance <api_key>"
    echo ""
    echo "【API访问】"
    echo "  访问地址: http://$server_ip:5000"
    echo ""
    echo "【首次使用】"
    echo "  1. 添加API密钥:"
    echo "     udp-key-manager add test_key 100 100000 \"测试账户\""
    echo ""
    echo "  2. 启动测试:"
    echo "     curl -X POST http://$server_ip:5000/api/start \\"
    echo "       -H \"Content-Type: application/json\" \\"
    echo "       -H \"X-API-Key: test_key\" \\"
    echo "       -d '{\"target_ip\":\"192.168.1.100\",\"target_port\":8080,\"duration\":60,\"total_rate\":1000,\"workers\":4}'"
    echo ""
    echo "  3. 查看统计:"
    echo "     curl http://$server_ip:5000/api/stats -H \"X-API-Key: test_key\""
    echo ""
    echo "【卸载】"
    echo "  /opt/udp_test_api/uninstall.sh"
    echo ""
    echo "============================================================================"
    echo ""
}

# 最终检查报告
final_check() {
    print_header
    echo "${CYAN}┌─────────────────────────────────────────────────────────────┐${NC}"
    echo "${CYAN}│${NC}  ${MAGENTA}安装完成检查${NC}                                                ${CYAN}│${NC}"
    echo "${CYAN}└─────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    CHECKS_PASSED=0
    CHECKS_FAILED=0
    
    # 检查Python3
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
        check_item "Python3安装" "PASS" "$PYTHON_VERSION"
    else
        check_item "Python3安装" "FAIL" "未找到"
    fi
    
    # 检查pip3
    if command -v pip3 &> /dev/null; then
        check_item "pip3安装" "PASS" "已安装"
    else
        check_item "pip3安装" "FAIL" "未找到"
    fi
    
    # 检查Flask
    if python3 -c "import flask" 2>/dev/null; then
        check_item "Flask依赖" "PASS" "已安装"
    else
        check_item "Flask依赖" "FAIL" "未安装"
    fi
    
    # 检查安装目录
    if [[ -d $INSTALL_DIR ]]; then
        check_item "安装目录" "PASS" "$INSTALL_DIR"
    else
        check_item "安装目录" "FAIL" "不存在"
    fi
    
    # 检查主程序
    if [[ -f $INSTALL_DIR/udp_stress_test_advanced.py ]]; then
        check_item "主程序文件" "PASS" "已部署"
    else
        check_item "主程序文件" "WARN" "需要手动上传"
    fi
    
    # 检查密钥文件
    if [[ -f $INSTALL_DIR/keys.json ]]; then
        check_item "密钥文件" "PASS" "已创建"
    else
        check_item "密钥文件" "FAIL" "未创建"
    fi
    
    # 检查管理工具
    if [[ -f $INSTALL_DIR/manage_keys.py ]]; then
        check_item "密钥管理工具" "PASS" "已创建"
    else
        check_item "密钥管理工具" "FAIL" "未创建"
    fi
    
    # 检查systemd服务
    if systemctl list-unit-files | grep -q "udp-test-api.service"; then
        check_item "systemd服务" "PASS" "已配置"
    else
        check_item "systemd服务" "FAIL" "未配置"
    fi
    
    # 检查服务状态
    if systemctl is-active --quiet udp-test-api 2>/dev/null; then
        check_item "服务运行状态" "PASS" "运行中"
    else
        check_item "服务运行状态" "WARN" "未运行（可能需要手动启动）"
    fi
    
    # 检查防火墙
    if firewall-cmd --list-ports 2>/dev/null | grep -q "5000/tcp"; then
        check_item "防火墙规则" "PASS" "端口5000已开放"
    else
        check_item "防火墙规则" "WARN" "端口5000未开放"
    fi
    
    echo ""
    echo "${CYAN}─────────────────────────────────────────────────────────────${NC}"
    echo -e "检查结果: ${GREEN}通过 $CHECKS_PASSED${NC} ${YELLOW}警告 $(($CHECKS_PASSED + $CHECKS_FAILED - $CHECKS_PASSED))${NC} ${RED}失败 $CHECKS_FAILED${NC}"
    echo "${CYAN}─────────────────────────────────────────────────────────────${NC}"
    echo ""
}

# 显示安装摘要
show_summary() {
    local server_ip=$(hostname -I | awk '{print $1}')
    
    print_header
    echo "${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo "${GREEN}║${NC}  ${MAGENTA}安装成功！${NC}                                                     ${GREEN}║${NC}"
    echo "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo "${CYAN}┌─────────────────────────────────────────────────────────────┐${NC}"
    echo "${CYAN}│${NC}  ${MAGAGENTA}服务信息${NC}                                                     ${CYAN}│${NC}"
    echo "${CYAN}├─────────────────────────────────────────────────────────────┤${NC}"
    echo "${CYAN}│${NC}  API地址: ${GREEN}http://$server_ip:5000${NC}                              ${CYAN}│${NC}"
    echo "${CYAN}│${NC}  安装目录: ${YELLOW}$INSTALL_DIR${NC}                                 ${CYAN}│${NC}"
    echo "${CYAN}│${NC}  日志位置: ${YELLOW}journalctl -u udp-test-api -f${NC}                    ${CYAN}│${NC}"
    echo "${CYAN}└─────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    echo "${CYAN}┌─────────────────────────────────────────────────────────────┐${NC}"
    echo "${CYAN}│${NC}  ${MAGENTA}快速开始${NC}                                                     ${CYAN}│${NC}"
    echo "${CYAN}├─────────────────────────────────────────────────────────────┤${NC}"
    echo "${CYAN}│${NC}  1. 添加密钥: ${YELLOW}udp-key-manager add test_key 100${NC}                 ${CYAN}│${NC}"
    echo "${CYAN}│${NC}  2. 查看密钥: ${YELLOW}udp-key-manager list${NC}                             ${CYAN}│${NC}"
    echo "${CYAN}│${NC}  3. 查看状态: ${YELLOW}systemctl status udp-test-api${NC}                    ${CYAN}│${NC}"
    echo "${CYAN}└─────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    echo "${YELLOW}提示: 如需查看详细使用说明，请参考 API文档: http://$server_ip:5000/${NC}"
    echo ""
}

# 显示使用说明
show_usage() {
    local server_ip=$(hostname -I | awk '{print $1}')
    
    echo ""
    echo "============================================================================"
    echo "安装完成！"
    echo "============================================================================"
    echo ""
    echo "【服务管理】"
    echo "  查看状态: systemctl status udp-test-api"
    echo "  启动服务: systemctl start udp-test-api"
    echo "  停止服务: systemctl stop udp-test-api"
    echo "  重启服务: systemctl restart udp-test-api"
    echo "  查看日志: journalctl -u udp-test-api -f"
    echo ""
    echo "【密钥管理】"
    echo "  添加密钥: udp-key-manager add <api_key> <balance> [max_rate] [description]"
    echo "  删除密钥: udp-key-manager remove <api_key>"
    echo "  充值:     udp-key-manager recharge <api_key> <amount>"
    echo "  列出密钥: udp-key-manager list"
    echo "  查询余额: udp-key-manager balance <api_key>"
    echo ""
    echo "【API访问】"
    echo "  访问地址: http://$server_ip:5000"
    echo ""
    echo "【首次使用】"
    echo "  1. 添加API密钥:"
    echo "     udp-key-manager add test_key 100 100000 \"测试账户\""
    echo ""
    echo "  2. 启动测试:"
    echo "     curl -X POST http://$server_ip:5000/api/start \\"
    echo "       -H \"Content-Type: application/json\" \\"
    echo "       -H \"X-API-Key: test_key\" \\"
    echo "       -d '{\"target_ip\":\"192.168.1.100\",\"target_port\":8080,\"duration\":60,\"total_rate\":1000,\"workers\":4}'"
    echo ""
    echo "  3. 查看统计:"
    echo "     curl http://$server_ip:5000/api/stats -H \"X-API-Key: test_key\""
    echo ""
    echo "【卸载】"
    echo "  /opt/udp_test_api/uninstall.sh"
    echo ""
    echo "============================================================================"
    echo ""
}

# 主流程
main() {
    print_header
    
    echo "${CYAN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo "${CYAN}║${NC}  ${MAGENTA}UDP 网络性能测试工具 - 增强版安装程序${NC}                        ${CYAN}║${NC}"
    echo "${CYAN}╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${YELLOW}⚠️  警告: 此工具仅用于授权的网络性能测试和防火墙压力测试${NC}"
    echo ""
    
    read -p "确认开始安装? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_info "安装已取消"
        exit 0
    fi
    
    echo ""
    
    # 环境检查
    environment_check
    
    # 开始安装
    print_info "开始安装，这可能需要10-20分钟..."
    echo ""
    
    check_root
    print_step "检测操作系统"
    detect_os
    
    print_step "配置系统环境"
    configure_system
    
    print_step "配置YUM软件源"
    configure_repos
    
    print_step "安装基础工具"
    install_base_tools
    
    print_step "安装Python 3.8"
    install_python_from_source
    
    print_step "升级pip"
    upgrade_pip
    
    print_step "安装Python依赖"
    install_python_dependencies
    
    print_step "创建安装目录"
    create_directory
    
    print_step "部署应用程序"
    deploy_application
    
    print_step "创建systemd服务"
    create_systemd_service
    
    print_step "配置防火墙"
    configure_firewall
    
    print_step "创建管理工具"
    create_admin_tool
    
    print_step "创建卸载脚本"
    create_uninstall_script
    
    print_step "启动服务"
    start_service
    
    # 最终检查
    print_step "运行安装完成检查"
    final_check
    
    # 显示摘要
    show_summary
    
    print_success "所有步骤完成！"
    echo ""
}

main