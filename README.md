# MCDDOS - UDP 网络性能测试工具

> ⚠️ **重要声明**: 本工具仅用于授权的网络性能测试和防火墙压力测试，请勿用于非法用途。

## 📖 简介

MCDDOS 是一个基于 Python 的 UDP 网络性能测试工具，专为防火墙压力测试和服务器负载评估设计。

## ✨ 核心特性

### 🔐 安全特性
- **API 密钥认证系统** - 防止未授权访问
- **余额管理系统** - 每个密钥独立账户，自动扣费
- **多密钥管理** - 支持创建多个密钥，每个独立计费
- **本地数据存储** - 密钥和统计数据持久化保存

### ⚡ 性能特性
- **多进程并发** - 可配置 1-50 个工作进程
- **高并发发送** - 支持最高 100 万包/秒
- **真实压力** - 每个 worker 独立发送，真实模拟多源攻击
- **灵活配置** - 可调整 worker 数量、总速率、包大小等参数

### 🛠️ 管理特性
- **可视化安装界面** - 带进度条的安装过程
- **系统环境检查** - 安装前自动检测系统配置
- **密钥管理工具** - 内置命令行密钥管理
- **REST API 接口** - 完整的 API 接口支持远程控制

## 📦 一键安装

### 方式一：一体化安装脚本（推荐）

只需上传一个文件即可完成所有安装：

```bash
# 1. 下载安装脚本
wget https://raw.githubusercontent.com/xiaoqitc/mcddos/main/install_all_in_one.sh

# 2. 添加执行权限
chmod +x install_all_in_one.sh

# 3. 运行安装
./install_all_in_one.sh
```

### 方式二：分步安装

如果需要分步安装，可以使用：

```bash
# 1. 下载主程序
wget https://raw.githubusercontent.com/xiaoqitc/mcddos/main/udp_stress_test_advanced.py

# 2. 下载安装脚本
wget https://raw.githubusercontent.com/xiaoqitc/mcddos/main/install_full_centos.sh

# 3. 运行安装
chmod +x install_full_centos.sh
./install_full_centos.sh
```

## 🚀 快速开始

### 1. 添加 API 密钥

```bash
# 添加测试密钥（余额 100，最大速率 100000 包/秒）
udp-key-manager add test_key_123 100 100000 "测试账户"

# 查看所有密钥
udp-key-manager list

# 充值
udp-key-manager recharge test_key_123 50
```

### 2. 启动测试

```bash
# 获取服务器 IP
SERVER_IP=$(hostname -I | awk '{print $1}')

# 启动测试
curl -X POST http://$SERVER_IP:5000/api/start \
  -H "Content-Type: application/json" \
  -H "X-API-Key: test_key_123" \
  -d '{
    "target_ip":"192.168.1.100",
    "target_port":8080,
    "duration":60,
    "total_rate":1000,
    "packet_size":1024,
    "workers":4
  }'
```

### 3. 监控测试

```bash
# 查看实时统计
curl http://$SERVER_IP:5000/api/stats -H "X-API-Key: test_key_123"

# 查看测试状态
curl http://$SERVER_IP:5000/api/status -H "X-API-Key: test_key_123"

# 停止测试
curl -X POST http://$SERVER_IP:5000/api/stop -H "X-API-Key: test_key_123"
```

## 📚 API 文档

### 基础 URL
```
http://服务器IP:5000
```

### API 端点

#### 1. GET / - API 首页
获取 API 文档和所有端点列表

#### 2. POST /api/start - 启动测试
**请求头:**
- `Content-Type: application/json`
- `X-API-Key: 你的密钥`

**请求体:**
```json
{
  "target_ip": "192.168.1.100",
  "target_port": 8080,
  "duration": 60,
  "total_rate": 1000,
  "packet_size": 1024,
  "workers": 4
}
```

**参数说明:**
- `target_ip` (必填): 目标服务器 IP 地址
- `target_port` (必填): 目标服务器端口 (1-65535)
- `duration` (可选): 测试持续时间，单位秒，默认 60，范围 1-300
- `total_rate` (可选): 总发送速率，包/秒，默认 1000，范围 1-1000000
- `packet_size` (可选): 数据包大小，字节，默认 1024，范围 1-65507
- `workers` (可选): 工作进程数，默认 4，范围 1-50

#### 3. POST /api/stop - 停止测试
停止当前运行的测试并返回最终结果

#### 4. GET /api/stats - 获取实时统计
获取当前测试的实时统计数据

#### 5. GET /api/results - 获取最终结果
获取测试完成后的最终统计结果

#### 6. GET /api/status - 获取当前状态
获取当前测试状态和配置信息

#### 7. POST /admin/keys/add - 添加密钥（管理员）
```json
{
  "api_key": "new_key",
  "balance": 100,
  "max_rate": 100000,
  "description": "新账户"
}
```

#### 8. POST /admin/keys/remove - 删除密钥（管理员）
```json
{
  "api_key": "key_to_remove"
}
```

#### 9. POST /admin/keys/recharge - 密钥充值（管理员）
```json
{
  "api_key": "key_to_recharge",
  "amount": 50
}
```

#### 10. GET /admin/keys/list - 列出所有密钥（管理员）

#### 11. GET /admin/keys/balance - 查询密钥余额
```
?api_key=your_key
```

## 🛠️ 服务管理

### 查看服务状态
```bash
systemctl status udp-test-api
```

### 启动服务
```bash
systemctl start udp-test-api
```

### 停止服务
```bash
systemctl stop udp-test-api
```

### 重启服务
```bash
systemctl restart udp-test-api
```

### 查看日志
```bash
journalctl -u udp-test-api -f
```

## 📁 文件说明

| 文件名 | 说明 |
|--------|------|
| `install_all_in_one.sh` | 一体化安装脚本（推荐，包含所有内容） |
| `install_full_centos.sh` | CentOS 完整安装脚本 |
| `udp_stress_test_advanced.py` | 主程序（增强版） |
| `udp_stress_test_api.py` | 主程序（基础版） |
| `udp_stress_test.py` | 命令行版本 |
| `udp_stress_test_gui.py` | GUI 版本 |
| `API使用说明.txt` | API 使用说明文档 |

## 🔧 系统要求

- **操作系统**: CentOS 7.x / RHEL 7.x
- **内存**: 至少 2GB RAM
- **磁盘**: 至少 2GB 可用空间
- **网络**: 需要外网访问（下载依赖）

## 📊 计费说明

- 计费方式：每 1000 个数据包扣 0.01 余额
- 余额不足将自动拒绝测试请求
- 可通过 `udp-key-manager recharge` 充值

## 🔒 安全建议

1. 仅在授权网络环境中使用
2. 建议在内网环境部署，不要暴露到公网
3. 如需公网访问，建议配置反向代理和 SSL 证书
4. 定期更新系统和依赖包
5. 限制访问 IP 范围（通过防火墙规则）

## 📝 示例场景

### 场景 1：测试防火墙 UDP 限速
```bash
curl -X POST http://服务器IP:5000/api/start \
  -H "Content-Type: application/json" \
  -H "X-API-Key: your_key" \
  -d '{
    "target_ip":"防火墙IP",
    "target_port":53,
    "duration":120,
    "total_rate":10000,
    "workers":10
  }'
```

### 场景 2：测试服务器 UDP 服务稳定性
```bash
curl -X POST http://服务器IP:5000/api/start \
  -H "Content-Type: application/json" \
  -H "X-API-Key: your_key" \
  -d '{
    "target_ip":"服务器IP",
    "target_port":8080,
    "duration":300,
    "total_rate":50000,
    "workers":20
  }'
```

## 🐛 故障排除

### 服务启动失败
```bash
# 查看详细日志
journalctl -u udp-test-api -n 50

# 检查端口占用
netstat -tuln | grep 5000
```

### Python 依赖问题
```bash
# 重新安装依赖
pip3 install flask
```

### 密钥问题
```bash
# 查看密钥列表
udp-key-manager list

# 检查密钥文件
cat /opt/udp_test_api/keys.json
```

## 📄 许可证

本项目仅供学习和授权的网络性能测试使用。

## 🤝 贡献

欢迎提交 Issue 和 Pull Request。

## 📮 联系方式

- GitHub: https://github.com/xiaoqitc/mcddos

## ⚠️ 免责声明

本工具仅用于授权的网络性能测试和防火墙压力测试。使用者需自行承担使用本工具产生的所有责任和后果。作者不对任何滥用或非法使用行为负责。

---

**MCDDOS** - 专业的 UDP 网络性能测试工具