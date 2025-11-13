# 本地开发环境配置指南

本文档介绍如何在本地使用 **Docker Redis + 命令行启动 Django/Celery** 的方式进行开发。

## 🎯 架构说明

- **Redis**: 通过 Docker 运行（使用 `docker-compose.redis-only.yml`）
- **Django**: 本地命令行启动（不使用 Docker）
- **Celery Worker**: 本地命令行启动
- **Celery Beat**: 本地命令行启动

## 📋 前置要求

### 1. 安装依赖

**系统要求**:
- Python 3.11+
- Docker & Docker Compose
- Redis CLI (可选，用于调试)

**Python 依赖**:
```bash
cd backend
pip install -r requirements.txt

# 如果使用虚拟环境（推荐）
python -m venv venv
source venv/bin/activate  # Linux/Mac
# 或
venv\Scripts\activate  # Windows

pip install -r requirements.txt
```

### 2. 安装 Playwright 浏览器（用于爬虫）
```bash
playwright install chromium
```

## 🚀 快速启动

### 方式一：使用启动脚本（推荐）

**Linux/Mac**:
```bash
cd backend
bash ../start-local.sh
```

**Windows**:
```cmd
cd backend
..\start-local.bat
```

脚本会自动：
1. ✅ 启动 Docker Redis
2. ✅ 执行数据库迁移
3. ✅ 创建管理员用户（如果不存在）
4. ✅ 显示后续启动命令

### 方式二：手动启动

#### 步骤 1: 启动 Redis

```bash
# 在项目根目录
docker-compose -f docker-compose.redis-only.yml up -d

# 查看 Redis 状态
docker ps | grep auto-ski-redis

# 查看 Redis 日志
docker logs auto-ski-redis
```

#### 步骤 2: 配置环境变量

```bash
cd backend

# 复制环境变量模板
cp .env.example .env

# 编辑 .env 文件
# 确保 REDIS_URL=redis://localhost:6379/0
```

**必需配置**:
```ini
# Redis (指向 Docker 中的 Redis)
REDIS_URL=redis://localhost:6379/0

# Django
DEBUG=True
SECRET_KEY=your-local-dev-secret-key
ALLOWED_HOSTS=localhost,127.0.0.1

# 数据库（本地使用 SQLite，无需配置）
USE_CLOUD_SQL=False

# X Cookie 认证（可选）
USE_AUTHENTICATED_SCRAPER=False

# AI 服务（可选）
AI_API_KEY_GOOGLE=your_gemini_api_key
```

#### 步骤 3: 数据库迁移和初始化

```bash
cd backend

# 执行迁移
python manage.py migrate

# 创建超级用户
python manage.py createsuperuser
# 或使用默认用户
python init_users.py
```

#### 步骤 4: 启动服务

**在 3 个不同的终端窗口中运行**:

**终端 1 - Django 开发服务器**:
```bash
cd backend
python manage.py runserver 0.0.0.0:8000
```

**终端 2 - Celery Worker**:
```bash
cd backend

# Linux/Mac
celery -A auto_ski_info worker -l info

# Windows
celery -A auto_ski_info worker -l info -P solo
```

**终端 3 - Celery Beat (定时任务调度器)**:
```bash
cd backend
celery -A auto_ski_info beat -l info
```

## 🔗 访问地址

启动成功后，可以访问：

- **后端 API**: http://localhost:8000
- **管理后台**: http://localhost:8000/admin/
  - 用户: `admin@example.com`
  - 密码: `admin@123`
- **API 文档**: http://localhost:8000/swagger/
- **Redis**: `localhost:6379`

## 🛠️ 开发工作流

### 修改代码后

Django 开发服务器会自动重载，无需重启。

如果修改了 Celery 任务代码，需要：
```bash
# Ctrl+C 停止 Celery Worker
# 然后重新启动
celery -A auto_ski_info worker -l info
```

### 查看 Redis 数据

```bash
# 进入 Redis 容器
docker exec -it auto-ski-redis redis-cli

# Redis 命令
> KEYS *
> GET some_key
> FLUSHALL  # 清空所有数据（谨慎使用）
```

### 查看 Celery 任务状态

```bash
# 在 Django shell 中
python manage.py shell

>>> from celery import current_app
>>> i = current_app.control.inspect()
>>> i.active()  # 查看正在运行的任务
>>> i.scheduled()  # 查看计划任务
```

## 🐛 调试技巧

### 1. 在 VS Code 中调试 Django

**.vscode/launch.json**:
```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Django",
      "type": "python",
      "request": "launch",
      "program": "${workspaceFolder}/backend/manage.py",
      "args": ["runserver", "0.0.0.0:8000"],
      "django": true,
      "justMyCode": false
    }
  ]
}
```

### 2. 在 VS Code 中调试 Celery Worker

```json
{
  "name": "Celery Worker",
  "type": "python",
  "request": "launch",
  "module": "celery",
  "args": ["-A", "auto_ski_info", "worker", "-l", "info"],
  "cwd": "${workspaceFolder}/backend",
  "env": {
    "DJANGO_SETTINGS_MODULE": "auto_ski_info.settings"
  }
}
```

### 3. 手动触发 Celery 任务

```bash
python manage.py shell

>>> from x_monitor.tasks import monitor_all_active_accounts
>>> result = monitor_all_active_accounts.delay()
>>> result.get()  # 等待任务完成并获取结果
```

## 📝 常见问题

### Redis 连接失败

**错误**: `Error 111 connecting to localhost:6379. Connection refused.`

**解决**:
```bash
# 检查 Redis 是否运行
docker ps | grep auto-ski-redis

# 如果没有运行，启动它
docker-compose -f docker-compose.redis-only.yml up -d

# 检查端口占用
# Linux/Mac
lsof -i :6379
# Windows
netstat -ano | findstr :6379
```

### Celery Worker 无法启动 (Windows)

**错误**: `ValueError: not enough values to unpack`

**解决**: Windows 不支持默认的 `prefork` 模式，使用 `solo` 模式：
```bash
celery -A auto_ski_info worker -l info -P solo
```

### 数据库迁移错误

```bash
# 删除数据库并重新迁移
rm backend/db.sqlite3
python manage.py migrate
python init_users.py
```

### Playwright 浏览器未安装

```bash
playwright install chromium

# 如果需要系统依赖
# Ubuntu/Debian
playwright install-deps chromium
```

## 🔄 切换到 Docker Compose 完整模式

如果需要切换回完整的 Docker Compose 模式：

```bash
# 停止本地服务和 Redis
Ctrl+C (所有终端窗口)
docker-compose -f docker-compose.redis-only.yml down

# 启动完整 Docker 环境
docker-compose up -d
```

## 🛑 停止服务

```bash
# 停止本地 Django/Celery (Ctrl+C)

# 停止 Redis
docker-compose -f docker-compose.redis-only.yml down

# 停止 Redis 但保留数据
docker stop auto-ski-redis
```

## 📚 相关文档

- **[README.md](README.md)** - 项目整体介绍
- **[LOCAL_SETUP.md](LOCAL_SETUP.md)** - 完整本地开发配置
- **[DOCKER_DEBUG.md](DOCKER_DEBUG.md)** - Docker 调试指南
- **[backend/MCP_INTEGRATION.md](backend/MCP_INTEGRATION.md)** - MCP 协议说明

---

**祝开发愉快！🚀**
