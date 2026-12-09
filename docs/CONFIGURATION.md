# 配置说明

> 版本：v1.4.0
> 配置文件：`config.json`，模板见仓库根目录 `config.example.json`

## 1. 读取顺序

应用按以下顺序取第一个可读且能解析的文件：

| 优先级 | 来源 | 适用场景 |
| --- | --- | --- |
| 1 | `RAG_CONFIG` 环境变量指定的绝对路径 | 临时调试、多套配置切换 |
| 2 | 应用同级目录的 `config.json` | 分发后按机器覆盖，无需重签名 |
| 3 | 应用包内 `Contents/Resources/config.json` | 构建时写入的默认值 |

解析失败（JSON 语法错误、字段类型不符）时自动尝试下一个来源，不会崩溃。

## 2. 字段

| 字段 | 类型 | 默认 | 说明 |
| --- | --- | --- | --- |
| `baseURL` | string | `https://address.333186.xyz` | 后端地址，不带结尾斜杠也可 |
| `startPath` | string | `/zh-CN/` | 起始路径与界面语言，如 `/en/`、`/ja/` |
| `hideIPRegion` | bool | `false` | 为 `true` 时用 CSS 隐藏上游 IP 面板 |
| `ipRegionFallback` | bool | `true` | 为 `true` 时启用客户端 IP 回退脚本 |

未知字段会被忽略，不影响启动。

## 3. 典型配置

### 3.1 公开实例

```json
{
  "baseURL": "https://address.333186.xyz",
  "startPath": "/zh-CN/",
  "hideIPRegion": false,
  "ipRegionFallback": true
}
```

### 3.2 自建后端

```json
{
  "baseURL": "http://127.0.0.1:8787",
  "startPath": "/zh-CN/",
  "hideIPRegion": false,
  "ipRegionFallback": true
}
```

`baseURL` 为 `127.0.0.1` 或 `localhost` 时，应用会执行 `deploy/docker-compose.yml` 并等待就绪。

### 3.3 精简界面

```json
{
  "baseURL": "https://address.333186.xyz",
  "startPath": "/en/",
  "hideIPRegion": true,
  "ipRegionFallback": false
}
```

关闭回退后，「按IP区域生成」会退回上游原始行为；公开实例没有服务端 GeoIP，会直接报「IP区域查询失败」。

## 4. 应用同级覆盖

```
/Applications/
├── 真实地址生成器.app
└── config.json
```

该文件优先级高于包内配置，修改后重启应用生效，不破坏签名。

## 5. 环境变量

| 变量 | 用途 |
| --- | --- |
| `RAG_CONFIG` | 指定配置文件绝对路径 |
| `RAG_DEBUG` | `1` 时启用 IP 回退调试日志，写入 `/tmp/ipregion-debug.log` |
| `RAG_DEPLOY_DIR` | 覆盖 `docker-compose.yml` 所在目录，默认取应用包上两级的 `deploy/` |

启动示例：

```bash
RAG_CONFIG="$HOME/.config/rag/config.json" open "dist/真实地址生成器.app"
```

## 6. 自建后端

`deploy/docker-compose.yml` 定义以下服务：

| 服务 | 镜像 | 端口 | 作用 |
| --- | --- | --- | --- |
| `postgres` | `postgres:16-bookworm` | 内部 | 地址与配置存储 |
| `bootstrap` | `daimon23/address:latest` | 一次性 | 初始化数据目录与密钥 |
| `migrate` | 同上 | 一次性 | 执行数据库迁移 |
| `api` | 同上 | `127.0.0.1:8787` | 对外 API |
| `sync` | 同上 | 内部 `8791` | 国家数据同步与调度 |
| `credential-broker` | 同上 | 内部 `8792` | 凭据代理 |

启动：

```bash
cd deploy
docker compose up -d
```

停止并保留数据：

```bash
docker compose stop
```

数据目录为 `deploy/data/`，运行时目录为 `deploy/runtime/`；两者均在 `.gitignore` 中，不进入仓库。

## 7. 已知限制

- 本地 Docker 模式已实现，本轮未在打包版上实测；就绪探测请求为 `/api/v1/ready`
- 中国大陆数据需要服务端单独同步并配置高德 Key，公开实例可能为空
- `baseURL` 指向公网地址时，应用不会启动本地容器
