#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
UDP 网络性能测试工具 - API版本
仅用于授权的网络性能测试和服务器负载评估
"""

import socket
import time
import threading
import json
from datetime import datetime
from flask import Flask, request, jsonify
import argparse

app = Flask(__name__)

# 全局测试实例
current_test = None
test_lock = threading.Lock()


class UDPStressTest:
    """UDP压力测试核心类"""
    
    def __init__(self, target_ip, target_port, duration=60, packets_per_second=100, packet_size=1024):
        self.target_ip = target_ip
        self.target_port = target_port
        self.duration = min(duration, 300)  # 限制最大300秒
        self.packets_per_second = packets_per_second
        self.packet_size = min(packet_size, 65507)  # UDP最大包大小
        
        self.running = False
        self.paused = False
        self.stats = {
            'total_packets': 0,
            'total_bytes': 0,
            'start_time': None,
            'errors': 0,
            'consecutive_errors': 0
        }
        
        self.max_consecutive_errors = 10
        self.stop_reason = None
        self.lock = threading.Lock()
        self.sender_thread = None
        
    def create_test_data(self):
        """创建测试数据包"""
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S.%f")[:-3]
        data = f"PERF_TEST_{timestamp}_".encode('utf-8')
        padding = b'X' * (self.packet_size - len(data))
        return data + padding
    
    def send_packets(self):
        """发送UDP数据包的核心逻辑"""
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.settimeout(1)
        
        interval = 1.0 / self.packets_per_second
        
        while self.running:
            if self.paused:
                time.sleep(0.1)
                continue
            
            try:
                packet = self.create_test_data()
                sock.sendto(packet, (self.target_ip, self.target_port))
                
                with self.lock:
                    self.stats['total_packets'] += 1
                    self.stats['total_bytes'] += len(packet)
                    self.stats['consecutive_errors'] = 0
                
                time.sleep(interval)
                
            except socket.error as e:
                with self.lock:
                    self.stats['errors'] += 1
                    self.stats['consecutive_errors'] += 1
                
                if self.stats['consecutive_errors'] >= self.max_consecutive_errors:
                    self.stop_reason = f"连续 {self.max_consecutive_errors} 次发送失败"
                    self.running = False
                    break
                
                time.sleep(0.1)
            except Exception as e:
                with self.lock:
                    self.stats['errors'] += 1
                    self.stats['consecutive_errors'] += 1
                time.sleep(0.1)
        
        sock.close()
    
    def start(self):
        """启动测试"""
        if self.running:
            return False, "测试已在运行中"
        
        self.running = True
        self.stats['start_time'] = time.time()
        self.stop_reason = None
        
        self.sender_thread = threading.Thread(target=self.send_packets)
        self.sender_thread.daemon = True
        self.sender_thread.start()
        
        return True, "测试已启动"
    
    def stop(self):
        """停止测试"""
        if not self.running:
            return False, "测试未在运行"
        
        self.running = False
        return True, "测试已停止"
    
    def pause(self):
        """暂停测试"""
        if not self.running:
            return False, "测试未在运行"
        self.paused = True
        return True, "测试已暂停"
    
    def resume(self):
        """恢复测试"""
        if not self.running:
            return False, "测试未在运行"
        self.paused = False
        return True, "测试已恢复"
    
    def get_stats(self):
        """获取实时统计信息"""
        with self.lock:
            elapsed = time.time() - self.stats['start_time'] if self.stats['start_time'] else 0
            packets = self.stats['total_packets']
            bytes_sent = self.stats['total_bytes']
            errors = self.stats['errors']
            consecutive_errors = self.stats['consecutive_errors']
            
            if elapsed > 0:
                pps = packets / elapsed
                mbps = (bytes_sent * 8) / (elapsed * 1000000)
            else:
                pps = 0
                mbps = 0
            
            remaining = max(0, self.duration - elapsed)
            
            return {
                'running': self.running,
                'paused': self.paused,
                'target': f"{self.target_ip}:{self.target_port}",
                'duration': self.duration,
                'elapsed': round(elapsed, 2),
                'remaining': round(remaining, 2),
                'total_packets': packets,
                'total_bytes': bytes_sent,
                'packets_per_second': round(pps, 2),
                'bandwidth_mbps': round(mbps, 2),
                'errors': errors,
                'consecutive_errors': consecutive_errors,
                'target_rate': self.packets_per_second,
                'packet_size': self.packet_size,
                'stop_reason': self.stop_reason
            }
    
    def get_final_results(self):
        """获取最终测试结果"""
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
            
            return {
                'total_elapsed': round(elapsed, 2),
                'total_packets': packets,
                'average_rate_pps': round(pps, 2),
                'total_bytes': bytes_sent,
                'total_mb': round(bytes_sent / 1024 / 1024, 2),
                'average_bandwidth_mbps': round(mbps, 2),
                'total_errors': errors,
                'success_rate': round((packets - errors) / packets * 100, 2) if packets > 0 else 0,
                'stop_reason': self.stop_reason
            }


# ==================== API 路由 ====================

@app.route('/', methods=['GET'])
def index():
    """API首页"""
    return jsonify({
        'name': 'UDP Stress Test API',
        'version': '1.0.0',
        'description': 'UDP网络性能测试工具API接口',
        'endpoints': {
            'POST /api/start': '启动新的测试',
            'POST /api/stop': '停止当前测试',
            'POST /api/pause': '暂停测试',
            'POST /api/resume': '恢复测试',
            'GET /api/stats': '获取实时统计信息',
            'GET /api/results': '获取最终测试结果',
            'GET /api/status': '获取当前状态'
        }
    })


@app.route('/api/start', methods=['POST'])
def start_test():
    """启动测试"""
    global current_test
    
    data = request.get_json()
    
    # 验证参数
    if not data:
        return jsonify({'success': False, 'error': '缺少JSON参数'}), 400
    
    target_ip = data.get('target_ip')
    target_port = data.get('target_port')
    duration = data.get('duration', 60)
    packets_per_second = data.get('packets_per_second', 100)
    packet_size = data.get('packet_size', 1024)
    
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
        packets_per_second = int(packets_per_second)
        if packets_per_second < 1 or packets_per_second > 100000:
            return jsonify({'success': False, 'error': '速率必须在1-100000包/秒之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '速率必须是数字'}), 400
    
    try:
        packet_size = int(packet_size)
        if packet_size < 1 or packet_size > 65507:
            return jsonify({'success': False, 'error': '包大小必须在1-65507字节之间'}), 400
    except (ValueError, TypeError):
        return jsonify({'success': False, 'error': '包大小必须是数字'}), 400
    
    with test_lock:
        # 如果有正在运行的测试，先停止
        if current_test and current_test.running:
            current_test.stop()
            time.sleep(0.5)
        
        # 创建新测试
        current_test = UDPStressTest(
            target_ip=target_ip,
            target_port=target_port,
            duration=duration,
            packets_per_second=packets_per_second,
            packet_size=packet_size
        )
        
        success, message = current_test.start()
        
        if success:
            return jsonify({
                'success': True,
                'message': message,
                'config': {
                    'target_ip': target_ip,
                    'target_port': target_port,
                    'duration': duration,
                    'packets_per_second': packets_per_second,
                    'packet_size': packet_size
                }
            })
        else:
            return jsonify({'success': False, 'error': message}), 400


@app.route('/api/stop', methods=['POST'])
def stop_test():
    """停止测试"""
    global current_test
    
    with test_lock:
        if not current_test or not current_test.running:
            return jsonify({'success': False, 'error': '没有正在运行的测试'}), 400
        
        success, message = current_test.stop()
        
        if success:
            results = current_test.get_final_results()
            return jsonify({
                'success': True,
                'message': message,
                'results': results
            })
        else:
            return jsonify({'success': False, 'error': message}), 400


@app.route('/api/pause', methods=['POST'])
def pause_test():
    """暂停测试"""
    global current_test
    
    with test_lock:
        if not current_test or not current_test.running:
            return jsonify({'success': False, 'error': '没有正在运行的测试'}), 400
        
        success, message = current_test.pause()
        
        if success:
            return jsonify({'success': True, 'message': message})
        else:
            return jsonify({'success': False, 'error': message}), 400


@app.route('/api/resume', methods=['POST'])
def resume_test():
    """恢复测试"""
    global current_test
    
    with test_lock:
        if not current_test or not current_test.running:
            return jsonify({'success': False, 'error': '没有正在运行的测试'}), 400
        
        success, message = current_test.resume()
        
        if success:
            return jsonify({'success': True, 'message': message})
        else:
            return jsonify({'success': False, 'error': message}), 400


@app.route('/api/stats', methods=['GET'])
def get_stats():
    """获取实时统计信息"""
    global current_test
    
    with test_lock:
        if not current_test:
            return jsonify({
                'running': False,
                'message': '没有活动的测试'
            })
        
        return jsonify(current_test.get_stats())


@app.route('/api/results', methods=['GET'])
def get_results():
    """获取最终测试结果"""
    global current_test
    
    with test_lock:
        if not current_test:
            return jsonify({
                'success': False,
                'error': '没有测试记录'
            }), 400
        
        return jsonify(current_test.get_final_results())


@app.route('/api/status', methods=['GET'])
def get_status():
    """获取当前状态"""
    global current_test
    
    with test_lock:
        if not current_test:
            return jsonify({
                'status': 'idle',
                'message': '没有活动的测试'
            })
        
        stats = current_test.get_stats()
        
        if stats['running']:
            if stats['paused']:
                status = 'paused'
            else:
                status = 'running'
        else:
            status = 'stopped'
        
        return jsonify({
            'status': status,
            'config': {
                'target_ip': current_test.target_ip,
                'target_port': current_test.target_port,
                'duration': current_test.duration,
                'target_rate': current_test.packets_per_second,
                'packet_size': current_test.packet_size
            }
        })


def main():
    """主函数"""
    parser = argparse.ArgumentParser(description='UDP Stress Test API Server')
    parser.add_argument('--host', default='0.0.0.0', help='API服务器监听地址')
    parser.add_argument('--port', type=int, default=5000, help='API服务器端口')
    parser.add_argument('--debug', action='store_true', help='启用调试模式')
    
    args = parser.parse_args()
    
    print("=" * 60)
    print("UDP 网络性能测试工具 - API服务")
    print("=" * 60)
    print("⚠️  警告: 此工具仅用于授权的网络性能测试")
    print("=" * 60)
    print(f"🚀 API服务启动在: http://{args.host}:{args.port}")
    print(f"📚 API文档: http://{args.host}:{args.port}/")
    print("=" * 60)
    print("\nAPI端点:")
    print("  POST /api/start    - 启动测试")
    print("  POST /api/stop     - 停止测试")
    print("  POST /api/pause    - 暂停测试")
    print("  POST /api/resume   - 恢复测试")
    print("  GET  /api/stats    - 获取实时统计")
    print("  GET  /api/results  - 获取最终结果")
    print("  GET  /api/status   - 获取状态")
    print("=" * 60)
    print("\n使用示例:")
    print(f'  curl -X POST http://{args.host}:{args.port}/api/start \\\')
    print('    -H "Content-Type: application/json" \\\')
    print('    -d \'{"target_ip":"192.168.1.1","target_port":8080}\'')
    print("=" * 60)
    print()
    
    app.run(host=args.host, port=args.port, debug=args.debug)


if __name__ == "__main__":
    main()