#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Minecraft 服务器玩家信息可视化获取工具
通过 API 获取服务器所有玩家的详细信息并展示
"""

import requests
import json
import csv
from datetime import datetime
from typing import List, Dict, Optional
import sys


class ServerPlayerViewer:
    """
    服务器玩家信息查看器类
    
    功能说明:
    1. 通过 API 获取服务器所有在线玩家信息
    2. 解析并格式化玩家数据
    3. 生成可视化的表格展示
    4. 支持导出为 CSV 文件
    
    主要方法:
    - fetch_players(): 从 API 获取玩家数据
    - parse_player_data(): 解析单个玩家信息
    - display_players(): 可视化展示玩家列表
    - export_to_csv(): 导出数据到 CSV 文件
    """
    
    def __init__(self, server_id: str, user_id: str, user_token: str):
        """
        初始化查看器
        
        参数说明:
            server_id: 服务器 ID (从 URL 或配置中获取)
            user_id: 用户 ID (用于认证)
            user_token: 用户令牌 (用于认证)
        """
        # API 端点配置
        self.api_url = "https://g79apigatewayobt.minecraft.cn/rental-server-player/query/search-by-server"
        
        # 认证信息
        self.server_id = server_id
        self.user_id = user_id
        self.user_token = user_token
        
        # 请求头配置 (模拟 curl 请求)
        self.headers = {
            'User-Agent': 'libhttpclient/1.0.0.0',
            'Accept-Encoding': 'gzip',
            'Content-Type': 'application/json',
            'x_trace_id': 'mvd3iaKkZI3HF2MaWEfq7HxQ2BuqWjMK',
            'priority': 'u=3',
            'user-id': user_id,
            'accept-language': 'zh-CN,zh-Hans;q=0.9',
            'user-token': user_token
        }
        
        # 请求体配置
        self.payload = {
            "status": 0,          # 状态筛选 (0: 正常)
            "server_id": server_id,  # 服务器 ID
            "order_type": 1,      # 排序类型
            "is_online": True,    # 只获取在线玩家
            "length": 50,         # 每页数量
            "offset": 0           # 起始偏移量
        }
        
        # 存储获取到的玩家数据
        self.players: List[Dict] = []
        self.total_count: int = 0
    
    def fetch_players(self) -> bool:
        """
        从 API 获取服务器玩家数据
        
        逻辑流程:
        1. 构造 POST 请求
        2. 发送请求到 API 端点
        3. 检查响应状态码
        4. 解析 JSON 响应
        5. 提取玩家列表和总数
        
        返回:
            bool: 成功返回 True，失败返回 False
        """
        try:
            print(f"🔍 正在获取服务器 {self.server_id} 的玩家信息...")
            
            # 发送 POST 请求获取玩家数据
            response = requests.post(
                self.api_url,
                headers=self.headers,
                json=self.payload,
                timeout=10
            )
            
            # 检查 HTTP 状态码
            if response.status_code != 200:
                print(f"❌ 请求失败，状态码: {response.status_code}")
                return False
            
            # 解析 JSON 响应
            data = response.json()
            
            # 检查 API 返回码
            if data.get('code') != 0:
                print(f"❌ API 错误: {data.get('message', '未知错误')}")
                return False
            
            # 提取玩家列表和总数
            self.players = data.get('entities', [])
            self.total_count = data.get('total', 0)
            
            print(f"✅ 成功获取 {len(self.players)} 个玩家信息 (总计: {self.total_count})")
            return True
            
        except requests.exceptions.Timeout:
            print("❌ 请求超时")
            return False
        except requests.exceptions.RequestException as e:
            print(f"❌ 请求异常: {e}")
            return False
        except json.JSONDecodeError:
            print("❌ 响应解析失败")
            return False
        except Exception as e:
            print(f"❌ 未知错误: {e}")
            return False
    
    def parse_player_data(self, player: Dict) -> Dict:
        """
        解析单个玩家的详细信息
        
        参数说明:
            player: API 返回的单个玩家原始数据
            
        逻辑流程:
        1. 提取基本信息 (ID, 名称, 头像)
        2. 解析等级和经验数据
        3. 转换时间戳为可读格式
        4. 提取装饰和 VIP 信息
        
        返回:
            Dict: 格式化后的玩家信息字典
        """
        # 获取玩家成长数据 (等级、经验等)
        pe_growth = player.get('pe_growth', {})
        
        # 解析创建时间戳 (转换为可读格式)
        create_ts = player.get('create_ts', 0)
        if create_ts > 0:
            # 假设时间戳是秒级，转换为日期时间
            create_time = datetime.fromtimestamp(create_ts).strftime('%Y-%m-%d %H:%M:%S')
        else:
            create_time = "未知"
        
        # 解析聊天气泡信息
        chat_bubble_id = pe_growth.get('chat_bubble_id', 0)
        if chat_bubble_id > 0:
            chat_bubble = f"✅ {chat_bubble_id}"
        else:
            chat_bubble = "❌ 无"
        
        # 解析在线状态
        is_online = player.get('is_online', False)
        online_status = "🟢 在线" if is_online else "🔴 离线"
        
        # 格式化经验值显示
        exp = pe_growth.get('exp', 0)
        need_exp = pe_growth.get('need_exp', 0)
        exp_display = f"{exp}/{need_exp}"
        
        # 格式化等级显示
        level = pe_growth.get('lv', 0)
        level_display = f"Lv.{level}"
        
        # 返回格式化的玩家信息
        return {
            'entity_id': player.get('entity_id', ''),
            'user_id': player.get('user_id', ''),
            'name': player.get('name', '未知'),
            'level': level_display,
            'exp': exp_display,
            'chat_bubble': chat_bubble,
            'create_time': create_time,
            'online_status': online_status,
            'is_vip': pe_growth.get('is_vip', False),
            'head_image': player.get('headImage', ''),
            'frame_id': player.get('frame_id', '')
        }
    
    def display_players(self):
        """
        可视化展示玩家列表
        
        逻辑流程:
        1. 遍历所有玩家数据
        2. 调用 parse_player_data 解析每个玩家
        3. 打印格式化的表格
        4. 显示统计信息
        
        展示内容包括:
        - 玩家基本信息 (ID, 名称)
        - 等级和经验
        - 装饰品 (聊天气泡)
        - 在线状态
        - 创建时间
        """
        if not self.players:
            print("❌ 没有玩家数据可显示")
            return
        
        # 打印表格标题
        print("\n" + "=" * 80)
        print(f"📊 服务器玩家信息列表 (共 {len(self.players)} 人在线)")
        print("=" * 80)
        
        # 遍历并解析每个玩家
        for idx, player in enumerate(self.players, 1):
            parsed = self.parse_player_data(player)
            
            # 打印单个玩家信息
            print(f"\n【玩家 {idx}】")
            print(f"  👤 名称: {parsed['name']}")
            print(f"  🆔 Entity ID: {parsed['entity_id']}")
            print(f"  🆔 User ID: {parsed['user_id']}")
            print(f"  ⭐ 等级: {parsed['level']}")
            print(f"  📈 经验: {parsed['exp']}")
            print(f"  💬 聊天气泡: {parsed['chat_bubble']}")
            print(f"  🟢 在线状态: {parsed['online_status']}")
            print(f"  📅 创建时间: {parsed['create_time']}")
            print(f"  👑 VIP: {'是' if parsed['is_vip'] else '否'}")
            print(f"  🖼️  头像: {parsed['head_image']}")
        
        # 打印统计信息
        print("\n" + "=" * 80)
        print("📈 统计信息")
        print("=" * 80)
        online_count = sum(1 for p in self.players if p.get('is_online', False))
        vip_count = sum(1 for p in self.players if p.get('pe_growth', {}).get('is_vip', False))
        avg_level = sum(p.get('pe_growth', {}).get('lv', 0) for p in self.players) / len(self.players) if self.players else 0
        
        print(f"  🟢 在线人数: {online_count}")
        print(f"  👑 VIP 玩家: {vip_count}")
        print(f"  ⭐ 平均等级: {avg_level:.2f}")
        print(f"  📊 服务器总人数: {self.total_count}")
        print("=" * 80 + "\n")
    
    def export_to_csv(self, filename: str = "players_data.csv"):
        """
        导出玩家数据到 CSV 文件
        
        参数说明:
            filename: 输出的 CSV 文件名
        
        逻辑流程:
        1. 解析所有玩家数据
        2. 准备 CSV 表头
        3. 写入玩家数据行
        4. 保存到文件
        
        CSV 格式参考:
        - 第一行: 字段名
        - 后续行: 各玩家的对应数据
        """
        if not self.players:
            print("❌ 没有数据可导出")
            return
        
        try:
            print(f"💾 正在导出到 {filename}...")
            
            # 准备 CSV 数据
            fieldnames = [
                'entity_id',
                'user_id', 
                'name',
                'level',
                'exp',
                'chat_bubble',
                'create_time',
                'online_status'
            ]
            
            # 打开文件并写入 CSV
            with open(filename, 'w', newline='', encoding='utf-8-sig') as csvfile:
                # 第一行: 字段名
                writer = csv.DictWriter(csvfile, fieldnames=fieldnames)
                writer.writeheader()
                
                # 写入每个玩家的数据
                for player in self.players:
                    parsed = self.parse_player_data(player)
                    writer.writerow({
                        'entity_id': parsed['entity_id'],
                        'user_id': parsed['user_id'],
                        'name': parsed['name'],
                        'level': parsed['level'],
                        'exp': parsed['exp'],
                        'chat_bubble': parsed['chat_bubble'],
                        'create_time': parsed['create_time'],
                        'online_status': parsed['online_status']
                    })
            
            print(f"✅ 成功导出 {len(self.players)} 条记录到 {filename}")
            
        except IOError as e:
            print(f"❌ 文件写入错误: {e}")
        except Exception as e:
            print(f"❌ 导出失败: {e}")


def main():
    """
    主函数 - 程序入口
    
    使用说明:
    1. 手动输入服务器 ID
    2. 用户 ID 和令牌使用默认值
    3. 创建查看器实例
    4. 获取玩家数据
    5. 展示和导出结果
    """
    print("=" * 80)
    print("🎮 Minecraft 服务器玩家信息查看器")
    print("=" * 80)
    
    # ========== 手动输入配置 ==========
    # 提示用户输入服务器 ID
    
    # 输入服务器 ID (从 URL 或 API 请求中获取)
    print("\n请输入服务器信息:")
    SERVER_ID = input("服务器 ID: ").strip()
    
    # 用户 ID (认证用) - 使用默认值
    USER_ID = "2934316606"
    
    # 用户令牌 (认证用，注意保密) - 使用默认值
    USER_TOKEN = "63gtajYgunyvoTQ81"
    
    # 导出文件名
    OUTPUT_CSV = "server_players.csv"
    # =================================
    
    # 验证输入
    if not SERVER_ID:
        print("\n❌ 错误: 服务器 ID 不能为空!")
        return
    
    # 创建查看器实例
    viewer = ServerPlayerViewer(
        server_id=SERVER_ID,
        user_id=USER_ID,
        user_token=USER_TOKEN
    )
    
    # 获取玩家数据
    if not viewer.fetch_players():
        print("❌ 获取玩家数据失败")
        sys.exit(1)
    
    # 可视化展示
    viewer.display_players()
    
    # 导出为 CSV 文件
    viewer.export_to_csv(OUTPUT_CSV)
    
    print("✅ 程序执行完成!")


if __name__ == "__main__":
    main()