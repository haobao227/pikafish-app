# 用户 Key 和权限管理测试说明

本文记录第一版用户 Key / 权限管理的测试方法。第一版仍兼容旧的 `ACCESS_KEY`，方便本地调试；正式用户建议使用后台生成的用户 Key。

## 功能范围

- 后台新增“用户 Key”页面，可以创建、重命名、启用、停用、删除 Key。
- 创建 Key 时只显示一次明文 Key，后台文件只保存 SHA-256 哈希。
- App 设置页把原来的 Access Key 文案改为“用户 Key”，并新增“校验 Key”按钮。
- HTTP 请求同时发送 `x-user-key` 和 `x-access-key`，兼容新旧服务端。
- WebSocket hello 同时发送 `userKey` 和 `accessKey`。
- 服务端按权限控制：
  - `online_engine`：线上引擎 WebSocket 分析。
  - `local_engine`：本地引擎 NNUE 资源下载。
  - `records_free`：免费线上棋谱。
  - `records_all`：全部线上棋谱。

## 后台测试

1. 启动服务端：
   ```powershell
   npm --prefix server run dev
   ```

2. 启动后台：
   ```powershell
   npm --prefix apps/admin run dev
   ```

3. 打开后台，进入“用户 Key”页面。

4. 新建一个 Key：
   - 名称：例如“测试用户”。
   - 权限：至少勾选 `线上引擎分析`、`免费线上棋谱`。
   - 点击创建后复制弹出的明文 Key。

5. 验证列表操作：
   - 重命名后列表立即刷新。
   - 停用后状态显示为“停用”。
   - 权限修改后列表中的权限文案变化。
   - 删除后列表中不再出现该 Key。

## App 测试

1. App 设置页填写服务地址，例如：
   ```text
   ws://10.0.2.2:3000/ws
   ```

2. 填入后台刚创建的用户 Key，点击“校验 Key”。

3. 预期结果：
   - 有效 Key 显示“可用”和权限列表。
   - 停用或删除后的 Key 校验失败。

4. 权限验证：
   - 有 `online_engine` 权限时，线上引擎分析可连接。
   - 移除 `online_engine` 后，线上引擎 WebSocket 会被拒绝。
   - 有 `local_engine` 权限时，可以下载本地引擎权重。
   - 移除 `local_engine` 后，下载本地引擎权重会提示权限不足。
   - 有 `records_free` 权限时，可以看到并下载免费线上棋谱。
   - 有 `records_all` 权限时，可以下载全部线上棋谱。

## 接口快速验证

把 `KEY` 替换为后台生成的明文 Key。

```powershell
curl.exe -H "x-user-key: KEY" http://127.0.0.1:3000/api/me
curl.exe -H "x-user-key: KEY" http://127.0.0.1:3000/api/records/categories
curl.exe -H "x-user-key: KEY" http://127.0.0.1:3000/api/engine-assets/manifest
```

## 数据文件

用户 Key 数据保存位置：

```text
server/data/admin/access-keys.json
```

注意：这个文件包含 Key 的哈希、权限和状态，属于运行数据。不要把真实线上数据提交到代码仓库。

## 后续扩展

- 用户账号和登录。
- 付费订单与套餐。
- 设备绑定。
- Key 使用次数、最近访问 IP 和下载统计。
- Key 到期提醒和批量导出。
