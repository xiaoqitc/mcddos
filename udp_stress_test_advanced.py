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