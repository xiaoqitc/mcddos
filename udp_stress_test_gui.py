#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
UDP 网络性能测试工具 - GUI 版本
仅用于授权的网络性能测试和服务器负载评估
"""

import socket
import time
import threading
from datetime import datetime
import tkinter as tk
from tkinter import ttk, scrolledtext, messagebox


class UDPStressTestGUI:
    def __init__(self, root):
        """
        初始化 GUI 界面
        
        参数:
            root: Tkinter 根窗口
        """
        self.root = root
        self.root.title("UDP 网络性能测试工具")
        self.root.geometry("700x600")
        self.root.resizable(True, True)
        
        # 测试状态
        self.running = False
        self.stats = {
            'total_packets': 0,
            'total_bytes': 0,
            'start_time': None,
            'errors': 0
        }
        
        # 连续错误检测配置
        self.consecutive_errors = 0
        self.max_consecutive_errors = 10
        self.stop_reason = None
        
        # 线程锁
        self.lock = threading.Lock()
        
        # 创建界面
        self.create_widgets()
        
    def create_widgets(self):
        """创建 GUI 组件"""
        # 主框架
        main_frame = ttk.Frame(self.root, padding="10")
        main_frame.grid(row=0, column=0, sticky=(tk.W, tk.E, tk.N, tk.S))
        
        # 配置行列权重
        self.root.columnconfigure(0, weight=1)
        self.root.rowconfigure(0, weight=1)
        main_frame.columnconfigure(1, weight=1)
        main_frame.rowconfigure(1, weight=1)
        
        # ========== 配置区域 ==========
        config_frame = ttk.LabelFrame(main_frame, text="测试配置", padding="10")
        config_frame.grid(row=0, column=0, columnspan=2, sticky=(tk.W, tk.E), pady=5)
        
        # 目标 IP
        ttk.Label(config_frame, text="目标 IP 地址:").grid(row=0, column=0, sticky=tk.W, pady=5)
        self.ip_entry = ttk.Entry(config_frame, width=30)
        self.ip_entry.grid(row=0, column=1, sticky=(tk.W, tk.E), padx=5, pady=5)
        
        # 目标端口
        ttk.Label(config_frame, text="目标端口:").grid(row=1, column=0, sticky=tk.W, pady=5)
        self.port_entry = ttk.Entry(config_frame, width=30)
        self.port_entry.grid(row=1, column=1, sticky=(tk.W, tk.E), padx=5, pady=5)
        
        # 测试持续时间
        ttk.Label(config_frame, text="持续时间(秒):").grid(row=2, column=0, sticky=tk.W, pady=5)
        self.time_entry = ttk.Entry(config_frame, width=30)
        self.time_entry.insert(0, "60")
        self.time_entry.grid(row=2, column=1, sticky=(tk.W, tk.E), padx=5, pady=5)
        
        # 发送速率
        ttk.Label(config_frame, text="发送速率(包/秒):").grid(row=3, column=0, sticky=tk.W, pady=5)
        self.rate_entry = ttk.Entry(config_frame, width=30)
        self.rate_entry.insert(0, "100")
        self.rate_entry.grid(row=3, column=1, sticky=(tk.W, tk.E), padx=5, pady=5)
        
        # 数据包大小
        ttk.Label(config_frame, text="数据包大小(字节):").grid(row=4, column=0, sticky=tk.W, pady=5)
        self.size_entry = ttk.Entry(config_frame, width=30)
        self.size_entry.insert(0, "1024")
        self.size_entry.grid(row=4, column=1, sticky=(tk.W, tk.E), padx=5, pady=5)
        
        # ========== 按钮区域 ==========
        button_frame = ttk.Frame(main_frame)
        button_frame.grid(row=1, column=0, columnspan=2, pady=15)
        
        # 居中容器
        button_container = ttk.Frame(button_frame)
        button_container.pack()
        
        self.start_button = ttk.Button(button_container, text="开始测试", command=self.start_test, width=15)
        self.start_button.pack(side=tk.LEFT, padx=10, pady=5)
        
        self.stop_button = ttk.Button(button_container, text="停止测试", command=self.stop_test, state=tk.DISABLED, width=15)
        self.stop_button.pack(side=tk.LEFT, padx=10, pady=5)
        
        self.clear_button = ttk.Button(button_container, text="清空日志", command=self.clear_log, width=15)
        self.clear_button.pack(side=tk.LEFT, padx=10, pady=5)
        
        # ========== 统计信息区域 ==========
        stats_frame = ttk.LabelFrame(main_frame, text="实时统计", padding="10")
        stats_frame.grid(row=2, column=0, columnspan=2, sticky=(tk.W, tk.E), pady=5)
        
        self.stats_labels = {}
        stats_items = [
            ("运行时间", "0.0s"),
            ("剩余时间", "0.0s"),
            ("已发送数据包", "0"),
            ("发送速率", "0.0 包/秒"),
            ("已发送数据", "0 字节"),
            ("网络带宽", "0.0 Mbps"),
            ("错误计数", "0"),
            ("连续错误", "0/10")
        ]
        
        for i, (label_text, default_value) in enumerate(stats_items):
            ttk.Label(stats_frame, text=f"{label_text}:").grid(row=i//2, column=(i%2)*2, sticky=tk.W, padx=5, pady=3)
            stats_label = ttk.Label(stats_frame, text=default_value, foreground="blue")
            stats_label.grid(row=i//2, column=(i%2)*2+1, sticky=tk.W, padx=5, pady=3)
            self.stats_labels[label_text] = stats_label
        
        # ========== 日志区域 ==========
        log_frame = ttk.LabelFrame(main_frame, text="测试日志", padding="10")
        log_frame.grid(row=3, column=0, columnspan=2, sticky=(tk.W, tk.E, tk.N, tk.S), pady=5)
        main_frame.rowconfigure(3, weight=1)
        
        self.log_text = scrolledtext.ScrolledText(log_frame, height=10, width=70)
        self.log_text.pack(fill=tk.BOTH, expand=True)
        
        # 配置日志文本样式
        self.log_text.tag_config("info", foreground="black")
        self.log_text.tag_config("success", foreground="green")
        self.log_text.tag_config("warning", foreground="orange")
        self.log_text.tag_config("error", foreground="red")
        
        # 添加欢迎信息
        self.log_message("欢迎使用 UDP 网络性能测试工具", "success")
        self.log_message("⚠️  警告: 此工具仅用于授权的网络性能测试", "warning")
        self.log_message("请填写测试配置后点击开始测试", "info")
    
    def log_message(self, message, level="info"):
        """
        添加日志消息
        
        参数:
            message: 日志消息
            level: 日志级别
        """
        timestamp = datetime.now().strftime("%H:%M:%S")
        self.log_text.insert(tk.END, f"[{timestamp}] {message}\n", level)
        self.log_text.see(tk.END)
    
    def clear_log(self):
        """清空日志"""
        self.log_text.delete(1.0, tk.END)
    
    def validate_input(self):
        """
        验证输入参数
        
        返回:
            tuple:
        """
        ip = self.ip_entry.get().strip()
        if not ip:
            return False, "请输入目标 IP 地址"
        
        try:
            port = int(self.port_entry.get().strip())
            if port < 1 or port > 65535:
                return False, "端口必须在 1-65535 之间"
        except ValueError:
            return False, "端口必须是数字"
        
        try:
            duration = int(self.time_entry.get().strip())
            if duration < 1 or duration > 300:
                return False, "测试时间必须在 1-300 秒之间"
        except ValueError:
            return False, "时间必须是数字"
        
        try:
            rate = int(self.rate_entry.get().strip())
            if rate < 1 or rate > 10000:
                return False, "速率必须在 1-10000 包/秒之间"
        except ValueError:
            return False, "速率必须是数字"
        
        try:
            size = int(self.size_entry.get().strip())
            if size < 1 or size > 65507:
                return False, "包大小必须在 1-65507 字节之间"
        except ValueError:
            return False, "包大小必须是数字"
        
        return True, ""
    
    def start_test(self):
        """开始测试"""
        # 验证输入
        valid, error_msg = self.validate_input()
        if not valid:
            messagebox.showerror("输入错误", error_msg)
            return
        
        # 获取配置
        self.target_ip = self.ip_entry.get().strip()
        self.target_port = int(self.port_entry.get().strip())
        self.duration = int(self.time_entry.get().strip())
        self.packets_per_second = int(self.rate_entry.get().strip())
        self.packet_size = int(self.size_entry.get().strip())
        
        # 确认开始
        confirm = messagebox.askyesno(
            "确认测试",
            f"确定要开始测试吗？\n\n"
            f"目标: {self.target_ip}:{self.target_port}\n"
            f"持续时间: {self.duration} 秒\n"
            f"速率: {self.packets_per_second} 包/秒\n"
            f"包大小: {self.packet_size} 字节"
        )
        
        if not confirm:
            return
        
        # 更新按钮状态
        self.start_button.config(state=tk.DISABLED)
        self.stop_button.config(state=tk.NORMAL)
        
        # 禁用输入框
        self.ip_entry.config(state=tk.DISABLED)
        self.port_entry.config(state=tk.DISABLED)
        self.time_entry.config(state=tk.DISABLED)
        self.rate_entry.config(state=tk.DISABLED)
        self.size_entry.config(state=tk.DISABLED)
        
        # 重置状态
        self.running = True
        self.stats = {
            'total_packets': 0,
            'total_bytes': 0,
            'start_time': time.time(),
            'errors': 0
        }
        self.consecutive_errors = 0
        self.stop_reason = None
        
        self.log_message(f"🚀 开始测试 - 目标: {self.target_ip}:{self.target_port}", "success")
        self.log_message(f"⏱️  持续时间: {self.duration} 秒", "info")
        self.log_message(f"📦 速率: {self.packets_per_second} 包/秒", "info")
        self.log_message(f"📏 包大小: {self.packet_size} 字节", "info")
        
        # 创建线程
        self.sender_thread = threading.Thread(target=self.send_packets)
        self.display_thread = threading.Thread(target=self.display_stats)
        
        self.sender_thread.daemon = True
        self.display_thread.daemon = True
        
        self.sender_thread.start()
        self.display_thread.start()
    
    def stop_test(self):
        """停止测试"""
        self.running = False
        self.log_message("⚠️  用户停止测试", "warning")
        
        # 等待线程结束
        if hasattr(self, 'sender_thread'):
            self.sender_thread.join(timeout=2)
        if hasattr(self, 'display_thread'):
            self.display_thread.join(timeout=2)
        
        # 显示最终结果
        self.show_final_results()
        
        # 恢复按钮状态
        self.start_button.config(state=tk.NORMAL)
        self.stop_button.config(state=tk.DISABLED)
        
        # 恢复输入框
        self.ip_entry.config(state=tk.NORMAL)
        self.port_entry.config(state=tk.NORMAL)
        self.time_entry.config(state=tk.NORMAL)
        self.rate_entry.config(state=tk.NORMAL)
        self.size_entry.config(state=tk.NORMAL)
    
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
                    self.consecutive_errors = 0
                
                time.sleep(interval)
                
            except socket.error as e:
                with self.lock:
                    self.stats['errors'] += 1
                    self.consecutive_errors += 1
                
                if self.consecutive_errors >= self.max_consecutive_errors:
                    self.stop_reason = f"连续 {self.max_consecutive_errors} 次发送失败，可能目标不可达"
                    self.log_message(f"❌ {self.stop_reason}", "error")
                    self.running = False
                    break
                
                self.log_message(f"❌ 发送错误: {e} (连续错误: {self.consecutive_errors}/{self.max_consecutive_errors})", "error")
                time.sleep(0.1)
            except Exception as e:
                with self.lock:
                    self.stats['errors'] += 1
                    self.consecutive_errors += 1
                
                if self.consecutive_errors >= self.max_consecutive_errors:
                    self.stop_reason = f"连续 {self.max_consecutive_errors} 次发送失败，发生未知错误"
                    self.log_message(f"❌ {self.stop_reason}", "error")
                    self.running = False
                    break
                
                self.log_message(f"⚠️  未知错误: {e} (连续错误: {self.consecutive_errors}/{self.max_consecutive_errors})", "warning")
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
            
            # 更新统计标签
            self.stats_labels["运行时间"].config(text=f"{elapsed:.1f}s")
            self.stats_labels["剩余时间"].config(text=f"{remaining:.1f}s")
            self.stats_labels["已发送数据包"].config(text=f"{packets:,}")
            self.stats_labels["发送速率"].config(text=f"{pps:.2f} 包/秒")
            self.stats_labels["已发送数据"].config(text=f"{bytes_sent:,} 字节")
            self.stats_labels["网络带宽"].config(text=f"{mbps:.2f} Mbps")
            self.stats_labels["错误计数"].config(text=f"{errors}")
            self.stats_labels["连续错误"].config(text=f"{consecutive_errors}/{self.max_consecutive_errors}")
            
            # 检查是否超时
            if elapsed >= self.duration:
                self.running = False
                self.log_message("⏱️  测试时间结束", "success")
                break
            
            time.sleep(0.5)
        
        # 测试结束后自动停止
        if not self.running and self.stop_button['state'] == tk.NORMAL:
            self.root.after(100, self.stop_test)
    
    def show_final_results(self):
        """显示最终结果"""
        with self.lock:
            elapsed = time.time() - self.stats['start_time']
            packets = self.stats['total_packets']
            bytes_sent = self.stats['total_bytes']
            errors = self.stats['errors']
            
            pps = packets / elapsed if elapsed > 0 else 0
            mbps = (bytes_sent * 8) / (elapsed * 1000000) if elapsed > 0 else 0
        
        self.log_message("=" * 50, "info")
        self.log_message("📊 测试完成 - 最终统计", "success")
        self.log_message("=" * 50, "info")
        
        if self.stop_reason:
            self.log_message(f"⚠️  停止原因: {self.stop_reason}", "warning")
        
        self.log_message(f"⏱️  实际运行时间: {elapsed:.2f} 秒", "info")
        self.log_message(f"📦 总发送数据包: {packets:,}", "success")
        self.log_message(f"📊 平均速率: {pps:.2f} 包/秒", "info")
        self.log_message(f"💾 总发送数据: {bytes_sent:,} 字节 ({bytes_sent / 1024 / 1024:.2f} MB)", "info")
        self.log_message(f"🚀 平均带宽: {mbps:.2f} Mbps", "success")
        self.log_message(f"❌ 错误计数: {errors}", "error")
        self.log_message("=" * 50, "info")


def main():
    """主函数"""
    root = tk.Tk()
    app = UDPStressTestGUI(root)
    root.mainloop()


if __name__ == "__main__":
    main()