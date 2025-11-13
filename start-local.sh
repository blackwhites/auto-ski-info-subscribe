#!/bin/bash
# 本地开发环境启动脚本 - Linux/Mac
# 使用 Docker Redis + 本地命令行启动 Django/Celery

set -e

echo "=========================================="
echo "本地开发环境启动"
echo "=========================================="

# 检查是否在 backend 目录
if [ ! -f "manage.py" ]; then
    echo "错误: 请在 backend 目录下运行此脚本"
    echo "用法: cd backend && bash ../start-local.sh"
    exit 1
fi

# 检查 .env 文件
if [ ! -f ".env" ]; then
    echo "警告: .env 文件不存在，正在从 .env.example 复制..."
    cp .env.example .env
    echo "请编辑 .env 文件，填入必要的配置"
fi

# 检查 Redis 是否运行
echo ""
echo "检查 Redis 状态..."
if ! docker ps | grep -q auto-ski-redis; then
    echo "Redis 未运行，正在启动 Docker Redis..."
    cd ..
    docker-compose -f docker-compose.redis-only.yml up -d
    cd backend
    echo "等待 Redis 启动..."
    sleep 3
else
    echo "✓ Redis 已运行"
fi

# 执行数据库迁移
echo ""
echo "执行数据库迁移..."
python manage.py migrate

# 创建超级用户（如果不存在）
echo ""
echo "检查管理员用户..."
python manage.py shell -c "
from accounts.models import User
if not User.objects.filter(email='admin@example.com').exists():
    User.objects.create_superuser(email='admin@example.com', password='admin@123')
    print('✓ 创建管理员用户: admin@example.com / admin@123')
else:
    print('✓ 管理员用户已存在')
" 2>/dev/null || echo "用户初始化完成"

# 收集静态文件（生产环境需要）
# python manage.py collectstatic --noinput

echo ""
echo "=========================================="
echo "启动完成！请在不同的终端窗口运行以下命令："
echo "=========================================="
echo ""
echo "终端 1 - Django 开发服务器:"
echo "  cd backend"
echo "  python manage.py runserver 0.0.0.0:8000"
echo ""
echo "终端 2 - Celery Worker:"
echo "  cd backend"
echo "  celery -A auto_ski_info worker -l info"
echo ""
echo "终端 3 - Celery Beat (定时任务):"
echo "  cd backend"
echo "  celery -A auto_ski_info beat -l info"
echo ""
echo "=========================================="
echo "访问地址:"
echo "  后端 API: http://localhost:8000"
echo "  管理后台: http://localhost:8000/admin/"
echo "  API 文档: http://localhost:8000/swagger/"
echo "=========================================="
echo ""
echo "停止 Redis: docker-compose -f docker-compose.redis-only.yml down"
echo ""
