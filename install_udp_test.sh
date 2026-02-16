#!/bin/bash
# ============================================================================
# UDP 测试工具自动安装脚本
# 用于在 Linux 服务器上自动部署 UDP 性能测试工具
# ============================================================================

set -e  # 遇到错误立即退出

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 打印带颜色的消息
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

# 检查是否为 root 用户
check_root() {
    if [[ $EUID -eq 0 ]]; then
        print_warning "正在以 root 用户运行"
        return 0
    else
        print_info "当前用户: $USER"
        return 1
    fi
}

# 检测操作系统
detect_os() {
    print_info "检测操作系统..."
    
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
        print_success "检测到系统: $OS $OS_VERSION"
    else
        print_error "无法检测操作系统"
        exit 1
    fi
}

# 检查并安装 Python3
install_python3() {
    print_info "检查 Python3 安装状态..."
    
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version | awk '{print $2}')
        print_success "Python3 已安装: $PYTHON_VERSION"
    else
        print_warning "Python3 未安装，正在安装..."
        
        case $OS in
            ubuntu|debian)
                apt-get update
                apt-get install -y python3 python3-pip
                ;;
            centos|rhel|fedora)
                yum install -y python3 python3-pip
                ;;
            alpine)
                apk add --no-cache python3 py3-pip
                ;;
            *)
                print_error "不支持的操作系统: $OS"
                exit 1
                ;;
        esac
        
        print_success "Python3 安装完成"
    fi
}

# 安装依赖
install_dependencies() {
    print_info "安装 Python 依赖..."
    
    # 使用 pip 安装依赖（当前脚本只使用 Python 标准库）
    # 如果将来需要额外依赖，可以在这里添加
    pip3 install --upgrade pip 2>/dev/null || true
    
    print_success "依赖安装完成"
}

# 创建安装目录
create_directory() {
    INSTALL_DIR="/opt/udp_test_tool"
    
    print_info "创建安装目录: $INSTALL_DIR"
    
    mkdir -p $INSTALL_DIR
    cd $INSTALL_DIR
    
    print_success "目录创建完成"
}

# 下载/创建测试脚本
setup_script() {
    print_info "设置 UDP 测试脚本..."
    
    cat > $INSTALL_DIR/udp_stress_test.py << 'EOF'
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
UDP 网络性能测试工具
仅用于授权的网络性能测试和服务器负载评估
"""

import socket
import time
import threading
from datetime import datetime

class UDPStressTest:
    def __init__(self, target_ip, target_port, duration=300, packets_per_second=100, packet_size=1024):
        """
        初始化 UDP 性能测试
        
        参数:
            target_ip: 目标服务器 IP 地址
            target_port: 目标服务器端口
            duration: 测试持续时间（秒），最大 300 秒
            packets_per_second: 每秒发送的数据包数量（速率限制）
            packet_size: 每个数据包的大小（字节）
        """
        self.target_ip = target_ip
        self.target_port = target_port
        self.duration = min(duration, 300)  # 限制最大 300 秒
        self.packets_per_second = packets_per_second
        self.packet_size = min(packet_size, 65507)  # UDP 最大包大小
        
        self.running = False
        self.stats = {
            'total_packets': 0,
            'total_bytes': 0,
            'start_time': None,
            'errors': 0
        }
        
        self.lock = threading.Lock()
        
    def create_test_data(self):
        """创建测试数据包"""
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        data = f"PERF_TEST_{timestamp}_".encode('utf-8')
        padding = b'X' * (self.packet_size - len(data))
        return data + padding
    
    def send_packets(self):
        """发送 UDP 数据包的核心逻辑"""
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.settimeout(1)
        
        interval = 1.0 / self.packets_per_second
        
        while self.running:
            try:
                packet = self.create_test_data()
                sock.sendto(packet, (self.target_ip, self.target_port))
                
                with self.lock:
                    self.stats['total_packets'] += 1
                    self.stats['total_bytes'] += len(packet)
                
                time.sleep(interval)
                
            except socket.error as e:
                with self.lock:
                    self.stats['errors'] += 1
                print(f"❌ 发送错误: {e}")
                time.sleep(0.1)
            except Exception as e:
                with self.lock:
                    self.stats['errors'] += 1
                print(f"⚠️  未知错误: {e}")
                time.sleep(0.1)
        
        sock.close()
    
    def display_stats(self):
        """实时显示统计信息"""
        while self.running:
            with self.lock:
                elapsed = time.time() - self.stats['start_time'] if self.stats['start_time'] else 0
                packets = self.stats['total_packets']
                bytes_sent = self.stats['total_bytes']
                errors = self.stats['errors']
                
                if elapsed > 0:
                    pps = packets / elapsed
                    mbps = (bytes_sent * 8) / (elapsed * 1000000)
                else:
                    pps = 0
                    mbps = 0
            
            remaining = max(0, self.duration - elapsed)
            
            # 清屏并显示统计
            print("\033[2J\033[H", end="")  # 清屏
            print("=" * 60)
            print("UDP 网络性能测试工具")
            print("=" * 60)
            print(f"🎯 目标: {self.target_ip}:{self.target_port}")
            print(f"⏱️  运行时间: {elapsed:.1f}s / {self.duration}s")
            print(f"⏳ 剩余时间: {remaining:.1f}s")
            print("-" * 60)
            print(f"📦 已发送数据包: {packets:,}")
            print(f"📊 发送速率: {pps:.2f} 包/秒")
            print(f"💾 已发送数据: {bytes_sent:,} 字节")
            print(f"🚀 网络带宽: {mbps:.2f} Mbps")
            print(f"❌ 错误计数: {errors}")
            print("-" * 60)
            print(f"📏 包大小: {self.packet_size} 字节")
            print(f"⚙️  目标速率: {self.packets_per_second} 包/秒")
            print("=" * 60)
            print("\n按 Ctrl+C 提前停止测试\n")
            
            time.sleep(1)
    
    def run(self):
        """运行性能测试"""
        print("\n" + "=" * 60)
        print("UDP 网络性能测试工具")
        print("=" * 60)
        print(f"⚠️  警告: 此工具仅用于授权的网络性能测试")
        print(f"🎯 目标: {self.target_ip}:{self.target_port}")
        print(f"⏱️  持续时间: {self.duration} 秒")
        print(f"📦 速率: {self.packets_per_second} 包/秒")
        print(f"📏 包大小: {self.packet_size} 字节")
        print("=" * 60)
        
        confirm = input("\n确认开始测试? (输入 'yes' 继续): ")
        if confirm.lower() != 'yes':
            print("❌ 测试已取消")
            return
        
        print("\n🚀 开始性能测试...\n")
        
        self.running = True
        self.stats['start_time'] = time.time()
        
        # 创建线程
        sender_thread = threading.Thread(target=self.send_packets)
        display_thread = threading.Thread(target=self.display_stats)
        
        sender_thread.daemon = True
        display_thread.daemon = True
        
        sender_thread.start()
        display_thread.start()
        
        # 等待测试完成或用户中断
        try:
            time.sleep(self.duration)
        except KeyboardInterrupt:
            print("\n\n⚠️  用户中断测试")
        
        self.running = False
        
        # 等待线程结束
        sender_thread.join(timeout=2)
        display_thread.join(timeout=2)
        
        # 显示最终结果
        with self.lock:
            elapsed = time.time() - self.stats['start_time']
            packets = self.stats['total_packets']
            bytes_sent = self.stats['total_bytes']
            errors = self.stats['errors']
            
            pps = packets / elapsed if elapsed > 0 else 0
            mbps = (bytes_sent * 8) / (elapsed * 1000000) if elapsed > 0 else 0
        
        print("\n" + "=" * 60)
        print("📊 测试完成 - 最终统计")
        print("=" * 60)
        print(f"⏱️  实际运行时间: {elapsed:.2f} 秒")
        print(f"📦 总发送数据包: {packets:,}")
        print(f"📊 平均速率: {pps:.2f} 包/秒")
        print(f"💾 总发送数据: {bytes_sent:,} 字节 ({bytes_sent / 1024 / 1024:.2f} MB)")
        print(f"🚀 平均带宽: {mbps:.2f} Mbps")
        print(f"❌ 错误计数: {errors}")
        print("=" * 60)


def main():
    print("=" * 60)
    print("UDP 网络性能测试工具")
    print("=" * 60)
    print("⚠️  警告: 此工具仅用于授权的网络性能测试")
    print("=" * 60)
    
    print("\n请输入测试配置:")
    
    target_ip = input("🎯 目标 IP 地址: ").strip()
    if not target_ip:
        print("❌ 错误: IP 地址不能为空")
        return
    
    try:
        target_port = int(input("🎯 目标端口: ").strip())
        if target_port < 1 or target_port > 65535:
            print("❌ 错误: 端口必须在 1-65535 之间")
            return
    except ValueError:
        print("❌ 错误: 端口必须是数字")
        return
    
    time_input = input("⏱️  测试持续时间（秒，默认 60）: ").strip()
    if time_input:
        try:
            duration = int(time_input)
            if duration < 1 or duration > 300:
                print("❌ 错误: 测试时间必须在 1-300 秒之间")
                return
        except ValueError:
            print("❌ 错误: 时间必须是数字")
            return
    else:
        duration = 60
    
    rate_input = input("📦 发送速率（包/秒，默认 100）: ").strip()
    if rate_input:
        try:
            rate = int(rate_input)
            if rate < 1 or rate > 10000:
                print("❌ 错误: 速率必须在 1-10000 包/秒之间")
                return
        except ValueError:
            print("❌ 错误: 速率必须是数字")
            return
    else:
        rate = 100
    
    size_input = input("📏 数据包大小（字节，默认 1024）: ").strip()
    if size_input:
        try:
            size = int(size_input)
            if size < 1 or size > 65507:
                print("❌ 错误: 包大小必须在 1-65507 字节之间")
                return
        except ValueError:
            print("❌ 错误: 包大小必须是数字")
            return
    else:
        size = 1024
    
    tester = UDPStressTest(
        target_ip=target_ip,
        target_port=target_port,
        duration=duration,
        packets_per_second=rate,
        packet_size=size
    )
    
    tester.run()


if __name__ == "__main__":
    main()
EOF
    
    chmod +x $INSTALL_DIR/udp_stress_test.py
    
    print_success "脚本创建完成"
}

# 创建启动脚本
create_launcher() {
    print_info "创建启动脚本..."
    
    cat > /usr/local/bin/udp-test << 'EOF'
#!/bin/bash
cd /opt/udp_test_tool
python3 udp_stress_test.py "$@"
EOF
    
    chmod +x /usr/local/bin/udp-test
    
    print_success "启动脚本创建完成: /usr/local/bin/udp-test"
}

# 配置防火墙（可选）
configure_firewall() {
    print_warning "防火墙配置"
    print_info "如果您需要允许外部访问，请手动配置防火墙规则"
    print_info "例如: firewall-cmd --add-port=<端口>/udp --permanent"
}

# 创建卸载脚本
create_uninstall_script() {
    print_info "创建卸载脚本..."
    
    cat > $INSTALL_DIR/uninstall.sh << 'EOF'
#!/bin/bash
echo "正在卸载 UDP 测试工具..."
rm -rf /opt/udp_test_tool
rm -f /usr/local/bin/udp-test
echo "卸载完成"
EOF
    
    chmod +x $INSTALL_DIR/uninstall.sh
    
    print_success "卸载脚本创建完成"
}

# 显示使用说明
show_usage() {
    echo ""
    echo "============================================================================"
    echo "安装完成！"
    echo "============================================================================"
    echo ""
    echo "使用方法:"
    echo "  方式 1: 使用全局命令"
    echo "    udp-test"
    echo ""
    echo "  方式 2: 直接运行脚本"
    echo "    python3 /opt/udp_test_tool/udp_stress_test.py"
    echo ""
    echo "  方式 3: 进入目录运行"
    echo "    cd /opt/udp_test_tool"
    echo "    python3 udp_stress_test.py"
    echo ""
    echo "卸载方法:"
    echo "  /opt/udp_test_tool/uninstall.sh"
    echo ""
    echo "============================================================================"
    echo ""
}

# 主安装流程
main() {
    echo ""
    echo "============================================================================"
    echo "UDP 测试工具自动安装脚本"
    echo "============================================================================"
    echo ""
    
    check_root
    detect_os
    install_python3
    install_dependencies
    create_directory
    setup_script
    create_launcher
    configure_firewall
    create_uninstall_script
    show_usage
    
    print_success "安装完成！"
}

# 执行主流程
main