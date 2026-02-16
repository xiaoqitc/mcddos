# ============================================================================
# UDP 网络性能测试工具 - 一体化安装脚本（完整版）
# 功能：API密钥认证、余额管理、多进程并发、防火墙压力测试
# 
# 使用方法：
#   1. 上传此文件到CentOS服务器
#   2. 执行: chmod +x install_all_in_one.sh && ./install_all_in_one.sh
#   3. 安装完成后使用: udp-key-manager 查看帮助
# 
# 常用命令：
#   udp-key-manager add <密钥> <余额> [最大速率] [描述]    # 添加密钥
#   udp-key-manager list                                  # 列出所有密钥
#   udp-key-manager recharge <密钥> <金额>                # 充值
#   systemctl status udp-test-api                         # 查看服务状态
# 
# API使用示例：
#   curl -X POST http://服务器IP:5000/api/start \\
#     -H "Content-Type: application/json" \\
#     -H "X-API-Key: 你的密钥" \\
#     -d '{"target_ip":"目标IP","target_port":端口,"duration":60,"total_rate":1000,"workers":4}'
# 
# ============================================================================

#!/bin/bash
# ============================================================================
# UDP 测试工具增强版 - 一体化安装脚本
# 包含主程序代码，只需上传这一个文件即可完成所有安装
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
    echo "${CYAN}║${NC}  ${MAGENTA}UDP 网络性能测试工具 - 一体化安装程序${NC}                       ${CYAN}║${NC}"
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
    
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
        check_item "操作系统" "PASS" "$OS $OS_VERSION"
    else
        check_item "操作系统" "FAIL" "无法检测"
        exit 1
    fi
    
    KERNEL_VERSION=$(uname -r)
    check_item "内核版本" "PASS" "$KERNEL_VERSION"
    
    CPU_CORES=$(nproc)
    check_item "CPU核心数" "PASS" "$CPU_CORES 核心"
    
    TOTAL_MEM=$(free -m | awk '/Mem:/ {print $2}')
    check_item "总内存" "PASS" "${TOTAL_MEM} MB"
    
    DISK_FREE=$(df -m / | awk 'NR==2 {print $4}')
    if [[ $DISK_FREE -gt 2048 ]]; then
        check_item "磁盘空间" "PASS" "${DISK_FREE} MB 可用"
    else
        check_item "磁盘空间" "WARN" "${DISK_FREE} MB 可用（建议至少2GB）"
    fi
    
    if ping -c 1 -W 3 8.8.8.8 &>/dev/null; then
        check_item "网络连接" "PASS" "外网可访问"
    else
        check_item "网络连接" "FAIL" "无法访问外网"
    fi
    
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
        check_item "Python3" "PASS" "已安装 $PYTHON_VERSION"
    else
        check_item "Python3" "WARN" "未安装，将自动安装"
    fi
    
    if command -v gcc &> /dev/null; then
        GCC_VERSION=$(gcc --version | head -n1 | awk '{print $3}')
        check_item "GCC编译器" "PASS" "已安装 $GCC_VERSION"
    else
        check_item "GCC编译器" "WARN" "未安装，将自动安装"
    fi
    
    if command -v make &> /dev/null; then
        check_item "Make工具" "PASS" "已安装"
    else
        check_item "Make工具" "WARN" "未安装，将自动安装"
    fi
    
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

install_base_tools() {
    print_info "安装基础工具和编译依赖..."
    if yum install -y wget curl vim net-tools telnet lsof htop \\
        gcc gcc-c++ make automake autoconf \\
        openssl-devel zlib-devel libffi-devel \\
        bzip2-devel readline-devel sqlite-devel \\
        tk-devel gdbm-devel db4-devel libpcap-devel \\
        ncurses-devel xz-devel git >/dev/null 2>&1; then
        print_success "基础工具安装完成"
    else
        print_error "基础工具安装失败"
        return 1
    fi
    return 0
}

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
    
    print_info "下载Python 3.8源码（约25MB）..."
    wget -q --timeout=60 --tries=3 --show-progress https://www.python.org/ftp/python/3.8.18/Python-3.8.18.tgz 2>&1 | grep --line-buffered -E "[0-9]+%" | sed -e "s,\([0-9][0-9]*\).*\1\n," | while read line; do printf "\r下载进度: [%3d%%]" "$line"; done
    echo ""
    
    if [[ ! -f Python-3.8.18.tgz ]]; then
        print_error "Python源码下载失败，尝试备用方案..."
        wget -q --timeout=60 --tries=3 https://cdn.openbsd.org/pub/OpenBSD/distfiles/python3/Python-3.8.18.tgz 2>&1 || \\
        wget -q --timeout=60 --tries=3 https://ftp.gnu.org/gnu/python/Python-3.8.18.tgz 2>&1 || {
            print_error "无法下载Python源码，请检查网络连接"
            return 1
        }
    fi
    
    print_success "Python源码下载完成"
    
    print_info "解压源码..."
    if tar -xzf Python-3.8.18.tgz; then
        print_success "解压完成"
    else
        print_error "解压失败"
        return 1
    fi
    
    cd Python-3.8.18
    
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
    
    print_info "创建软链接..."
    ln -sf /usr/local/bin/python3.8 /usr/bin/python3
    ln -sf /usr/local/bin/pip3.8 /usr/bin/pip3
    
    print_info "配置动态库路径..."
    echo "/usr/local/lib" > /etc/ld.so.conf.d/python3.conf
    ldconfig
    
    print_success "Python 3.8安装完成"
    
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

upgrade_pip() {
    print_info "升级pip..."
    if python3 -m pip install --upgrade pip setuptools wheel -i https://pypi.tuna.tsinghua.edu.cn/simple >/dev/null 2>&1; then
        print_success "pip升级完成"
    else
        print_warning "pip升级失败，继续安装"
    fi
    return 0
}

install_python_dependencies() {
    print_info "安装Python依赖..."
    if python3 -m pip install flask -i https://pypi.tuna.tsinghua.edu.cn/simple >/dev/null 2>&1; then
        print_success "Python依赖安装完成"
    else
        print_error "Python依赖安装失败"
        return 1
    fi
    return 0
}

create_directory() {
    print_info "创建安装目录: $INSTALL_DIR"
    mkdir -p $INSTALL_DIR
    mkdir -p $INSTALL_DIR/logs
    mkdir -p $INSTALL_DIR/data
    mkdir -p $INSTALL_DIR/backup
    print_success "目录创建完成"
    return 0
}

# 部署主程序（从脚本内嵌代码生成）
deploy_application() {
    print_info "部署主程序..."
    
    # 提取脚本中主程序部分
    sed -n '/^# ===== 主程序代码开始 =====$/,/^# ===== 主程序代码结束 =====$/p' "$0" | sed '1d;$d' > $INSTALL_DIR/udp_stress_test_advanced.py
    
    if [[ -f $INSTALL_DIR/udp_stress_test_advanced.py ]]; then
        chmod +x $INSTALL_DIR/udp_stress_test_advanced.py
        print_success "主程序部署完成"
    else
        print_error "主程序部署失败"
        return 1
    fi
    
    if [[ ! -f $INSTALL_DIR/keys.json ]]; then
        cat > $INSTALL_DIR/keys.json << 'EOF'
{}
EOF
        print_success "密钥文件创建完成"
    fi
    
    return 0
}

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
    return 0
}

configure_firewall() {
    print_info "配置防火墙..."
    
    if systemctl is-active --quiet firewalld; then
        firewall-cmd --permanent --add-port=5000/tcp
        firewall-cmd --reload
        print_success "防火墙规则已更新"
    else
        print_warning "firewalld未运行，跳过防火墙配置"
    fi
    return 0
}

create_admin_tool() {
    print_info "创建密钥管理工具..."
    
    cat > $INSTALL_DIR/manage_keys.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""密钥管理工具"""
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
    
    cat > /usr/local/bin/udp-key-manager << 'EOF'
#!/bin/bash
cd /opt/udp_test_api
python3 manage_keys.py "$@"
EOF
    
    chmod +x /usr/local/bin/udp-key-manager
    
    print_success "管理工具创建完成"
    return 0
}

create_uninstall_script() {
    print_info "创建卸载脚本..."
    
    cat > $INSTALL_DIR/uninstall.sh << 'EOF'
#!/bin/bash
echo "正在卸载 UDP 测试工具..."

read -p "确认卸载? (y/n): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "取消卸载"
    exit 0
fi

systemctl stop udp-test-api 2>/dev/null || true
systemctl disable udp-test-api 2>/dev/null || true

rm -f /etc/systemd/system/udp-test-api.service
systemctl daemon-reload

rm -rf /opt/udp_test_api

rm -f /usr/local/bin/udp-key-manager

if systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --remove-port=5000/tcp 2>/dev/null || true
    firewall-cmd --reload 2>/dev/null || true
fi

echo "卸载完成"
EOF
    
    chmod +x $INSTALL_DIR/uninstall.sh
    print_success "卸载脚本创建完成"
    return 0
}

start_service() {
    print_info "启动服务..."
    
    if [[ ! -f $INSTALL_DIR/udp_stress_test_advanced.py ]]; then
        print_warning "主程序不存在，无法启动服务"
        print_info "请先上传 udp_stress_test_advanced.py 到 $INSTALL_DIR/"
        print_info "然后执行: systemctl start udp-test-api"
        return 0
    fi
    
    systemctl enable udp-test-api
    systemctl start udp-test-api
    
    sleep 2
    
    if systemctl is-active --quiet udp-test-api; then
        print_success "服务启动成功"
    else
        print_error "服务启动失败"
        systemctl status udp-test-api
        return 1
    fi
    return 0
}

final_check() {
    print_header
    echo "${CYAN}┌─────────────────────────────────────────────────────────────┐${NC}"
    echo "${CYAN}│${NC}  ${MAGENTA}安装完成检查${NC}                                                ${CYAN}│${NC}"
    echo "${CYAN}└─────────────────────────────────────────────────────────────┘${NC}"
    echo ""
    
    CHECKS_PASSED=0
    CHECKS_FAILED=0
    
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
        check_item "Python3安装" "PASS" "$PYTHON_VERSION"
    else
        check_item "Python3安装" "FAIL" "未找到"
    fi
    
    if command -v pip3 &> /dev/null; then
        check_item "pip3安装" "PASS" "已安装"
    else
        check_item "pip3安装" "FAIL" "未找到"
    fi
    
    if python3 -c "import flask" 2>/dev/null; then
        check_item "Flask依赖" "PASS" "已安装"
    else
        check_item "Flask依赖" "FAIL" "未安装"
    fi
    
    if [[ -d $INSTALL_DIR ]]; then
        check_item "安装目录" "PASS" "$INSTALL_DIR"
    else
        check_item "安装目录" "FAIL" "不存在"
    fi
    
    if [[ -f $INSTALL_DIR/udp_stress_test_advanced.py ]]; then
        check_item "主程序文件" "PASS" "已部署"
    else
        check_item "主程序文件" "WARN" "需要手动上传"
    fi
    
    if [[ -f $INSTALL_DIR/keys.json ]]; then
        check_item "密钥文件" "PASS" "已创建"
    else
        check_item "密钥文件" "FAIL" "未创建"
    fi
    
    if [[ -f $INSTALL_DIR/manage_keys.py ]]; then
        check_item "密钥管理工具" "PASS" "已创建"
    else
        check_item "密钥管理工具" "FAIL" "未创建"
    fi
    
    if systemctl list-unit-files | grep -q "udp-test-api.service"; then
        check_item "systemd服务" "PASS" "已配置"
    else
        check_item "systemd服务" "FAIL" "未配置"
    fi
    
    if systemctl is-active --quiet udp-test-api 2>/dev/null; then
        check_item "服务运行状态" "PASS" "运行中"
    else
        check_item "服务运行状态" "WARN" "未运行（可能需要手动启动）"
    fi
    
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

show_summary() {
    local server_ip=$(hostname -I | awk '{print $1}')
    
    print_header
    echo "${GREEN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo "${GREEN}║${NC}  ${MAGENTA}安装成功！${NC}                                                     ${GREEN}║${NC}"
    echo "${GREEN}╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo "${CYAN}┌─────────────────────────────────────────────────────────────┐${NC}"
    echo "${CYAN}│${NC}  ${MAGENTA}服务信息${NC}                                                     ${CYAN}│${NC}"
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

# 主流程
main() {
    print_header
    
    echo "${CYAN}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo "${CYAN}║${NC}  ${MAGENTA}UDP 网络性能测试工具 - 一体化安装程序${NC}                       ${CYAN}║${NC}"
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
    
    environment_check
    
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
    
    print_step "运行安装完成检查"
    final_check
    
    show_summary
    
    print_success "所有步骤完成！"
    echo ""
}

# ===== 主程序代码开始 =====
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
UDP 网络性能测试工具 - 增强版
功能：API密钥认证、余额管理、多进程并发、防火墙压力测试
仅用于授权的网络性能测试和服务器负载评估
"""

import socket
import time
import threading
import json
import hashlib
import os
import sys
from datetime import datetime
from flask import Flask, request, jsonify
from multiprocessing import Process, Queue, Manager
import argparse

app = Flask(__name__)

# 全局变量
current_tests = {}
test_lock = threading.Lock()
keys_file = "/opt/udp_test_api/keys.json"
stats_file = "/opt/udp_test_api/stats.json"


class KeyManager:
    """密钥管理器"""
    
    def __init__(self):
        self.keys = {}
        self.keys_file = keys_file
        self.stats_file = stats_file
        self.load_keys()
        self.load_stats()
    
    def load_keys(self):
        """加载密钥"""
        try:
            if os.path.exists(self.keys_file):
                with open(self.keys_file, 'r', encoding='utf-8') as f:
                    self.keys = json.load(f)
        except Exception as e:
            print(f"加载密钥失败: {e}")
            self.keys = {}
    
    def save_keys(self):
        """保存密钥"""
        try:
            os.makedirs(os.path.dirname(self.keys_file), exist_ok=True)
            with open(self.keys_file, 'w', encoding='utf-8') as f:
                json.dump(self.keys, f, indent=2, ensure_ascii=False)
            return True
        except Exception as e:
            print(f"保存密钥失败: {e}")
            return False
    
    def load_stats(self):
        """加载统计数据"""
        try:
            if os.path.exists(self.stats_file):
                with open(self.stats_file, 'r', encoding='utf-8') as f:
                    self.stats = json.load(f)
            else:
                self.stats = {}
        except Exception as e:
            print(f"加载统计失败: {e}")
            self.stats = {}
    
    def save_stats(self):
        """保存统计数据"""
        try:
            with open(self.stats_file, 'w', encoding='utf-8') as f:
                json.dump(self.stats, f, indent=2, ensure_ascii=False)
            return True
        except Exception as e:
            print(f"保存统计失败: {e}")
            return False
    
    def add_key(self, api_key, balance, max_rate=100000, description=""):
        """添加密钥"""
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
        """删除密钥"""
        if api_key not in self.keys:
            return False, "密钥不存在"
        
        del self.keys[api_key]
        if self.save_keys():
            return True, "密钥删除成功"
        return False, "删除密钥失败"
    
    def recharge(self, api_key, amount):
        """充值"""
        if api_key not in self.keys:
            return False, "密钥不存在"
        
        self.keys[api_key]['balance'] += float(amount)
        if self.save_keys():
            return True, f"充值成功，当前余额: {self.keys[api_key]['balance']}"
        return False, "充值失败"
    
    def deduct(self, api_key, amount):
        """扣费"""
        if api_key not in self.keys:
            return False, "密钥不存在"
        
        if self.keys[api_key]['balance'] < amount:
            return False, "余额不足"
        
        self.keys[api_key]['balance'] -= float(amount)
        if self.save_keys():
            return True, "扣费成功"
        return False, "扣费失败"
    
    def get_balance(self, api_key):
        """获取余额"""
        if api_key not in self.keys:
            return False, "密钥不存在"
        return True, self.keys[api_key]['balance']
    
    def update_stats(self, api_key, packets, bytes_sent):
        """更新统计"""
        if api_key in self.keys:
            self.keys[api_key]['total_packets'] += packets
            self.keys[api_key]['total_bytes'] += bytes_sent
            self.keys[api_key]['total_tests'] += 1
            self.save_keys()
    
    def validate_key(self, api_key):
        """验证密钥"""
        return api_key in self.keys
    
    def list_keys(self):
        """列出所有密钥"""
        return self.keys


class UDPStressTestWorker:
    """UDP压力测试工作进程"""
    
    def __init__(self, worker_id, target_ip, target_port, duration, rate, packet_size, result_queue):
        self.worker_id = worker_id
        self.target_ip = target_ip
        self.target_port = target_port
        self.duration = duration
        self.rate = rate
        self.packet_size = packet_size
        self.result_queue = result_queue
        self.running = False
        self.stats = {
            'total_packets': 0,
            'total_bytes': 0,
            'errors': 0
        }
    
    def create_test_data(self):
        """创建测试数据包"""
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S.%f")[:-3]
        data = f"WORKER_{self.worker_id}_TEST_{timestamp}_".encode('utf-8')
        padding = b'X' * (self.packet_size - len(data))
        return data + padding
    
    def run(self):
        """运行测试"""
        self.running = True
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.settimeout(1)
        
        interval = 1.0 / self.rate
        start_time = time.time()
        
        while self.running and (time.time() - start_time) < self.duration:
            try:
                packet = self.create_test_data()
                sock.sendto(packet, (self.target_ip, self.target_port))
                self.stats['total_packets'] += 1
                self.stats['total_bytes'] += len(packet)
                time.sleep(interval)
            except Exception as e:
                self.stats['errors'] += 1
                time.sleep(0.01)
        
        sock.close()
        
        # 发送结果
        self.result_queue.put({
            'worker_id': self.worker_id,
            'stats': self.stats,
            'elapsed': time.time() - start_time
        })


class UDPStressTest:
    """UDP压力测试主类"""
    
    def __init__(self, test_id, api_key, target_ip, target_port, duration=60, 
                 total_rate=1000, packet_size=1024, workers=4):
        self.test_id = test_id
        self.api_key = api_key
        self.target_ip = target_ip
        self.target_port = target_port
        self.duration = min(duration, 300)
        self.total_rate = total_rate
        self.packet_size = min(packet_size, 65507)
        self.workers = workers
        
        self.running = False
        self.paused = False
        self.processes = []
        self.result_queue = Queue()
        self.key_manager = KeyManager()
        
        # 计算每个worker的速率
        self.worker_rate = max(1, self.total_rate // self.workers)
        
        # 计算费用（简单计费：每1000个包扣0.01）
        self.estimated_cost = (self.total_rate * self.duration / 1000) * 0.01
    
    def start(self):
        """启动测试"""
        if self.running:
            return False, "测试已在运行中"
        
        # 验证余额
        success, balance = self.key_manager.get_balance(self.api_key)
        if not success:
            return False, "无效的API密钥"
        
        if balance < self.estimated_cost:
            return False, f"余额不足，需要: {self.estimated_cost:.2f}，当前: {balance:.2f}"
        
        # 扣费
        success, msg = self.key_manager.deduct(self.api_key, self.estimated_cost)
        if not success:
            return False, f"扣费失败: {msg}"
        
        self.running = True
        self.start_time = time.time()
        
        # 创建并启动工作进程
        for i in range(self.workers):
            worker = UDPStressTestWorker(
                worker_id=i,
                target_ip=self.target_ip,
                target_port=self.target_port,
                duration=self.duration,
                rate=self.worker_rate,
                packet_size=self.packet_size,
                result_queue=self.result_queue
            )
            p = Process(target=worker.run)
            p.start()
            self.processes.append(p)
        
        return True, "测试已启动"
    
    def stop(self):
        """停止测试"""
        if not self.running:
            return False, "测试未在运行"
        
        self.running = False
        
        # 停止所有进程
        for p in self.processes:
            if p.is_alive():
                p.terminate()
                p.join(timeout=2)
        
        return True, "测试已停止"
    
    def get_stats(self):
        """获取统计信息"""
        if not self.running:
            return None
        
        elapsed = time.time() - self.start_time
        remaining = max(0, self.duration - elapsed)
        
        # 从队列获取结果
        results = []
        while not self.result_queue.empty():
            try:
                results.append(self.result_queue.get_nowait())
            except:
                break
        
        # 计算总统计
        total_packets = sum(r['stats']['total_packets'] for r in results)
        total_bytes = sum(r['stats']['total_bytes'] for r in results)
        total_errors = sum(r['stats']['errors'] for r in results)
        
        if elapsed > 0:
            pps = total_packets / elapsed
            mbps = (total_bytes * 8) / (elapsed * 1000000)
        else:
            pps = 0
            mbps = 0
        
        return {
            'test_id': self.test_id,
            'running': self.running,
            'paused': self.paused,
            'target': f"{self.target_ip}:{self.target_port}",
            'duration': self.duration,
            'elapsed': round(elapsed, 2),
            'remaining': round(remaining, 2),
            'total_packets': total_packets,
            'total_bytes': total_bytes,
            'packets_per_second': round(pps, 2),
            'bandwidth_mbps': round(mbps, 2),
            'errors': total_errors,
            'workers': self.workers,
            'target_rate': self.total_rate,
            'packet_size': self.packet_size,
            'estimated_cost': self.estimated_cost
        }
    
    def get_final_results(self):
        """获取最终结果"""
        elapsed = time.time() - self.start_time if self.start_time else 0
        
        # 等待所有进程完成
        results = []
        for p in self.processes:
            if p.is_alive():
                p.join(timeout=2)
        
        while not self.result_queue.empty():
            try:
                results.append(self.result_queue.get_nowait())
            except:
                break
        
        total_packets = sum(r['stats']['total_packets'] for r in results)
        total_bytes = sum(r['stats']['total_bytes'] for r in results)
        total_errors = sum(r['stats']['errors'] for r in results)
        
        if elapsed > 0:
            pps = total_packets / elapsed
            mbps = (total_bytes * 8) / (elapsed * 1000000)
        else:
            pps = 0
            mbps = 0
        
        # 更新密钥统计
        self.key_manager.update_stats(self.api_key, total_packets, total_bytes)
        
        return {
            'test_id': self.test_id,
            'total_elapsed': round(elapsed, 2),
            'total_packets': total_packets,
            'average_rate_pps': round(pps, 2),
            'total_bytes': total_bytes,
            'total_mb': round(total_bytes / 1024 / 1024, 2),
            'average_bandwidth_mbps': round(mbps, 2),
            'total_errors': total_errors,
            'success_rate': round((total_packets - total_errors) / total_packets * 100, 2) if total_packets > 0 else 0,
            'workers': self.workers,
            'actual_cost': self.estimated_cost
        }


# 全局密钥管理器
key_manager = KeyManager()


# ==================== API 路由 ====================

@app.route('/', methods=['GET'])
def index():
    """API首页"""
    return jsonify({
        'name': 'UDP Stress Test Advanced API',
        'version': '2.0.0',
        'description': 'UDP网络性能测试工具API接口 - 增强版',
        'features': ['API密钥认证', '余额管理', '多进程并发', '防火墙压力测试'],
        'endpoints': {
            'POST /api/start': '启动新的测试（需要API密钥）',
            'POST /api/stop': '停止当前测试',
            'GET /api/stats': '获取实时统计信息',
            'GET /api/results': '获取最终测试结果',
            'GET /api/status': '获取当前状态',
            'POST /admin/keys/add': '添加API密钥（管理员）',
            'POST /admin/keys/remove': '删除API密钥（管理员）',
            'POST /admin/keys/recharge': '密钥充值（管理员）',
            'GET /admin/keys/list': '列出所有密钥（管理员）',
            'GET /admin/keys/balance': '查询密钥余额'
        }
    })


def check_api_key():
    """检查API密钥"""
    api_key = request.headers.get('X-API-Key') or request.args.get('api_key')
    if not api_key:
        return None, jsonify({'success': False, 'error': '缺少API密钥'}), 401
    
    if not key_manager.validate_key(api_key):
        return None, jsonify({'success': False, 'error': '无效的API密钥'}), 403
    
    return api_key, None, None


@app.route('/api/start', methods=['POST'])
def start_test():
    """启动测试"""
    api_key, error_response, status_code = check_api_key()
    if error_response:
        return error_response, status_code
    
    data = request.get_json()
    
    if not data:
        return jsonify({'success': False, 'error': '缺少JSON参数'}), 400
    
    target_ip = data.get('target_ip')
    target_port = data.get('target_port')
    duration = data.get('duration', 60)
    total_rate = data.get('total_rate', 1000)
    packet_size = data.get('packet_size', 1024)
    workers = data.get('workers', 4)
    
    # 参数验证
    if not target_ip:
        return jsonify({'success': False, 'error': '缺少target_ip参数'}), 400
    
    try:
        target_port = int(target_port)
        if target_port < 1 or target_port > 65535:
            return jsonify({'success': False, 'error': '端口必须在1-65535之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '端口必须是数字'}), 400
    
    try:
        duration = int(duration)
        if duration < 1 or duration > 300:
            return jsonify({'success': False, 'error': '持续时间必须在1-300秒之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '持续时间必须是数字'}), 400
    
    try:
        total_rate = int(total_rate)
        if total_rate < 1 or total_rate > 1000000:
            return jsonify({'success': False, 'error': '速率必须在1-1000000包/秒之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '速率必须是数字'}), 400
    
    try:
        packet_size = int(packet_size)
        if packet_size < 1 or packet_size > 65507:
            return jsonify({'success': False, 'error': '包大小必须在1-65507字节之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '包大小必须是数字'}), 400
    
    try:
        workers = int(workers)
        if workers < 1 or workers > 50:
            return jsonify({'success': False, 'error': '工作进程数必须在1-50之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '工作进程数必须是数字'}), 400
    
    with test_lock:
        # 检查是否已有测试
        if api_key in current_tests and current_tests[api_key].running:
            current_tests[api_key].stop()
            time.sleep(0.5)
        
        # 创建新测试
        test_id = f"{int(time.time())}_{api_key[:8]}"
        test = UDPStressTest(
            test_id=test_id,
            api_key=api_key,
            target_ip=target_ip,
            target_port=target_port,
            duration=duration,
            total_rate=total_rate,
            packet_size=packet_size,
            workers=workers
        )
        
        current_tests[api_key] = test
        
        success, message = test.start()
        
        if success:
            return jsonify({
                'success': True,
                'message': message,
                'test_id': test_id,
                'config': {
                    'target_ip': target_ip,
                    'target_port': target_port,
                    'duration': duration,
                    'total_rate': total_rate,
                    'packet_size': packet_size,
                    'workers': workers
                },
                'estimated_cost': test.estimated_cost
            })
        else:
            return jsonify({'success': False, 'error': message}), 400


@app.route('/api/stop', methods=['POST'])
def stop_test():
    """停止测试"""
    api_key, error_response, status_code = check_api_key()
    if error_response:
        return error_response, status_code
    
    with test_lock:
        if api_key not in current_tests or not current_tests[api_key].running:
            return jsonify({'success': False, 'error': '没有正在运行的测试'}), 400
        
        test = current_tests[api_key]
        success, message = test.stop()
        
        if success:
            results = test.get_final_results()
            return jsonify({
                'success': True,
                'message': message,
                'results': results
            })
        else:
            return jsonify({'success': False, 'error': message}), 400


@app.route('/api/stats', methods=['GET'])
def get_stats():
    """获取实时统计"""
    api_key, error_response, status_code = check_api_key()
    if error_response:
        return error_response, status_code
    
    with test_lock:
        if api_key not in current_tests:
            return jsonify({
                'running': False,
                'message': '没有活动的测试'
            })
        
        stats = current_tests[api_key].get_stats()
        if stats:
            return jsonify(stats)
        else:
            return jsonify({'running': False, 'message': '测试已结束'})


@app.route('/api/results', methods=['GET'])
def get_results():
    """获取最终结果"""
    api_key, error_response, status_code = check_api_key()
    if error_response:
        return error_response, status_code
    
    with test_lock:
        if api_key not in current_tests:
            return jsonify({
                'success': False,
                'error': '没有测试记录'
            }), 400
        
        return jsonify(current_tests[api_key].get_final_results())


@app.route('/api/status', methods=['GET'])
def get_status():
    """获取当前状态"""
    api_key, error_response, status_code = check_api_key()
    if error_response:
        return error_response, status_code
    
    with test_lock:
        if api_key not in current_tests:
            return jsonify({
                'status': 'idle',
                'message': '没有活动的测试'
            })
        
        test = current_tests[api_key]
        stats = test.get_stats()
        
        if stats and stats['running']:
            status = 'running'
        else:
            status = 'stopped'
        
        # 获取余额
        success, balance = key_manager.get_balance(api_key)
        
        return jsonify({
            'status': status,
            'test_id': test.test_id,
            'balance': balance if success else 0,
            'config': {
                'target_ip': test.target_ip,
                'target_port': test.target_port,
                'duration': test.duration,
                'total_rate': test.total_rate,
                'packet_size': test.packet_size,
                'workers': test.workers
            }
        })


@app.route('/admin/keys/add', methods=['POST'])
def add_key():
    """添加API密钥（管理员）"""
    data = request.get_json()
    
    if not data:
        return jsonify({'success': False, 'error': '缺少JSON参数'}), 400
    
    api_key = data.get('api_key')
    balance = data.get('balance', 100)
    max_rate = data.get('max_rate', 100000)
    description = data.get('description', '')
    
    if not api_key:
        return jsonify({'success': False, 'error': '缺少api_key参数'}), 400
    
    try:
        balance = float(balance)
        if balance < 0:
            return jsonify({'success': False, 'error': '余额不能为负数'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '余额必须是数字'}), 400
    
    success, message = key_manager.add_key(api_key, balance, max_rate, description)
    
    if success:
        return jsonify({'success': True, 'message': message})
    else:
        return jsonify({'success': False, 'error': message}), 400


@app.route('/admin/keys/remove', methods=['POST'])
def remove_key():
    """删除API密钥（管理员）"""
    data = request.get_json()
    
    if not data:
        return jsonify({'success': False, 'error': '缺少JSON参数'}), 400
    
    api_key = data.get('api_key')
    
    if not api_key:
        return jsonify({'success': False, 'error': '缺少api_key参数'}), 400
    
    success, message = key_manager.remove_key(api_key)
    
    if success:
        return jsonify({'success': True, 'message': message})
    else:
        return jsonify({'success': False, 'error': message}), 400


@app.route('/admin/keys/recharge', methods=['POST'])
def recharge_key():
    """密钥充值（管理员）"""
    data = request.get_json()
    
    if not data:
        return jsonify({'success': False, 'error': '缺少JSON参数'}), 400
    
    api_key = data.get('api_key')
    amount = data.get('amount')
    
    if not api_key:
        return jsonify({'success': False, 'error': '缺少api_key参数'}), 400
    
    if amount is None:
        return jsonify({'success': False, 'error': '缺少amount参数'}), 400
    
    try:
        amount = float(amount)
        if amount <= 0:
            return jsonify({'success': False, 'error': '充值金额必须大于0'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '充值金额必须是数字'}), 400
    
    success, message = key_manager.recharge(api_key, amount)
    
    if success:
        return jsonify({'success': True, 'message': message})
    else:
        return jsonify({'success': False, 'error': message}), 400


@app.route('/admin/keys/list', methods=['GET'])
def list_keys():
    """列出所有密钥（管理员）"""
    keys = key_manager.list_keys()
    # 隐藏密钥部分信息
    safe_keys = {}
    for k, v in keys.items():
        safe_keys[k[:8] + '***'] = {
            'balance': v['balance'],
            'max_rate': v['max_rate'],
            'description': v['description'],
            'created_at': v['created_at'],
            'total_packets': v['total_packets'],
            'total_bytes': v['total_bytes'],
            'total_tests': v['total_tests']
        }
    return jsonify(safe_keys)


@app.route('/admin/keys/balance', methods=['GET'])
def get_key_balance():
    """查询密钥余额"""
    api_key = request.args.get('api_key')
    
    if not api_key:
        return jsonify({'success': False, 'error': '缺少api_key参数'}), 400
    
    success, balance = key_manager.get_balance(api_key)
    
    if success:
        return jsonify({'success': True, 'balance': balance})
    else:
        return jsonify({'success': False, 'error': '密钥不存在'}), 404


def main():
    """主函数"""
    parser = argparse.ArgumentParser(description='UDP Stress Test Advanced API Server')
    parser.add_argument('--host', default='0.0.0.0', help='API服务器监听地址')
    parser.add_argument('--port', type=int, default=5000, help='API服务器端口')
    parser.add_argument('--debug', action='store_true', help='启用调试模式')
    
    args = parser.parse_args()
    
    print("=" * 60)
    print("UDP 网络性能测试工具 - 增强版 API")
    print("=" * 60)
    print("⚠️  警告: 此工具仅用于授权的网络性能测试")
    print("=" * 60)
    print("🔑 功能特性:")
    print("  - API密钥认证")
    print("  - 余额管理系统")
    print("  - 多进程并发")
    print("  - 防火墙压力测试")
    print("=" * 60)
    print(f"🚀 API服务启动在: http://{args.host}:{args.port}")
    print(f"📚 API文档: http://{args.host}:{args.port}/")
    print("=" * 60)
    print("\n首次使用请先添加API密钥:")
    print(f'  curl -X POST http://{args.host}:{args.port}/admin/keys/add \\
')
    print('    -H "Content-Type: application/json" \\
')
    print('    -d \'{"api_key":"your_api_key","balance":100,"description":"测试账户"}\'')
    print("=" * 60)
    print()
    
    app.run(host=args.host, port=args.port, debug=args.debug)


if __name__ == "__main__":
    main()
# ===== 主程序代码结束 =====
EOF