#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
UDP 网络性能测试工具
仅用于授权的网络性能测试和服务器负载评估
"""

import socket
import time
import threading
import argparse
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
        
        # 连续错误检测配置
        self.consecutive_errors = 0  # 连续错误计数
        self.max_consecutive_errors = 10  # 最大连续错误数，超过则停止测试
        self.stop_reason = None  # 停止原因
        
        self.lock = threading.Lock()
        
    def create_test_data(self):
        """创建测试数据包"""
        # 使用简单可识别的测试数据模式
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
                    self.consecutive_errors = 0  # 成功发送，重置连续错误计数
                
                time.sleep(interval)
                
            except socket.error as e:
                with self.lock:
                    self.stats['errors'] += 1
                    self.consecutive_errors += 1
                
                # 检查是否达到最大连续错误数
                if self.consecutive_errors >= self.max_consecutive_errors:
                    self.stop_reason = f"连续 {self.max_consecutive_errors} 次发送失败，可能目标不可达"
                    print(f"\n❌ {self.stop_reason}")
                    self.running = False
                    break
                
                print(f"❌ 发送错误: {e} (连续错误: {self.consecutive_errors}/{self.max_consecutive_errors})")
                time.sleep(0.1)
            except Exception as e:
                with self.lock:
                    self.stats['errors'] += 1
                    self.consecutive_errors += 1
                
                # 检查是否达到最大连续错误数
                if self.consecutive_errors >= self.max_consecutive_errors:
                    self.stop_reason = f"连续 {self.max_consecutive_errors} 次发送失败，发生未知错误"
                    print(f"\n❌ {self.stop_reason}")
                    self.running = False
                    break
                
                print(f"⚠️  未知错误: {e} (连续错误: {self.consecutive_errors}/{self.max_consecutive_errors})")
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
                consecutive_errors = self.consecutive_errors
                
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
            print(f"⚠️  连续错误: {consecutive_errors}/{self.max_consecutive_errors}")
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
        print(f"⚠️  连续失败 {self.max_consecutive_errors} 次将自动停止")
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
            while self.running and (time.time() - self.stats['start_time']) < self.duration:
                time.sleep(0.1)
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
        
        # 显示停止原因
        if self.stop_reason:
            print(f"⚠️  停止原因: {self.stop_reason}")
        elif elapsed < self.duration:
            print(f"⚠️  测试提前结束 (可能用户中断)")
        
        print(f"⏱️  实际运行时间: {elapsed:.2f} 秒")
        print(f"📦 总发送数据包: {packets:,}")
        print(f"📊 平均速率: {pps:.2f} 包/秒")
        print(f"💾 总发送数据: {bytes_sent:,} 字节 ({bytes_sent / 1024 / 1024:.2f} MB)")
        print(f"🚀 平均带宽: {mbps:.2f} Mbps")
        print(f"❌ 错误计数: {errors}")
        print("=" * 60)


def main():
    """
    主函数 - 交互式输入配置
    
    使用说明:
    1. 输入目标服务器 IP 地址
    2. 输入目标服务器端口
    3. 配置测试参数（可选）
    4. 开始性能测试
    """
    print("=" * 60)
    print("UDP 网络性能测试工具")
    print("=" * 60)
    print("⚠️  警告: 此工具仅用于授权的网络性能测试")
    print("=" * 60)
    
    # ========== 交互式输入配置 ==========
    print("\n请输入测试配置:")
    
    # 输入目标服务器 IP 地址
    target_ip = input("🎯 目标 IP 地址: ").strip()
    if not target_ip:
        print("❌ 错误: IP 地址不能为空")
        return
    
    # 输入目标服务器端口
    try:
        target_port = int(input("🎯 目标端口: ").strip())
        if target_port < 1 or target_port > 65535:
            print("❌ 错误: 端口必须在 1-65535 之间")
            return
    except ValueError:
        print("❌ 错误: 端口必须是数字")
        return
    
    # 输入测试持续时间（默认 60 秒）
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
    
    # 输入发送速率（默认 100 包/秒）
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
    
    # 输入数据包大小（默认 1024 字节）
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
    # =================================
    
    # 创建并运行测试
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