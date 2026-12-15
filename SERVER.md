# 隔离 API 回归测试

在 Windows x64、Python 3.11 以上环境，项目根目录执行 `python scripts/server.py`。也可以传入已下载的 Windows amd64 可执行文件路径作为唯一参数。脚本不接受服务器地址，每次使用单独的临时数据库、随机口令、127.0.0.1 随机端口，结束时停止进程并清理临时目录。

固定 [Readeck 0.23.6](https://codeberg.org/readeck/readeck/releases/tag/0.23.6)。脚本校验发行方提供的 SHA-256 后才执行。更新版本时同时核对发行方哈希和 OAuth 页面表单。临时路径含 # 时本机 SQLite 无法打开，使用常规 Windows 用户临时目录运行。

2026-12-15 在 Python 3.14 和官方 Windows 二进制实测通过以下检查。

- 无凭据访问被拒，注册 OAuth 客户端、申请设备码、临时用户登录并批准设备，换取 Bearer。权限范围与客户端一致，包含 bookmarks:read、bookmarks:write 和 profile:read。
- 读取用户资料、空列表，在本机回环地址创建书签，等待服务端处理完成。更新收藏、归档、中文标签和阅读进度，逐字段比对回读。
- 验证 offset=100 返回空列表、按中文标签查询、创建含中文名和标签及收藏条件的集合并回读。标注列表、集合列表及带 since 的同步接口返回成功。GET 请求不要附带 application/json 的 Content-Type，该版本同步端点会误读空请求体并返回 422。
- 删除请求成功。撤销授权后旧令牌访问被拒。

测试服务仅用于 Python 协议回归，未由设备上的 HAP 发起。回环地址的书签只用于元数据回读，未覆盖正文抽取、标注写入、永久删除、跨设备同步冲突或 UI。

