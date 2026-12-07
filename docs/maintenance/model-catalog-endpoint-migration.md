# 模型目录接口迁移与「无法选择模型」故障笔记

日期：2026-12-08 · 现象版本：dsh-go 1.7.1 及更早 · 主机：DSH 0.2.3-alpha.4 · 修复版本：dsh-go 1.7.2（提交 `521f56eea`）

## 现象

- 连 Pocket 主机（或直连 / 中继）时，点「选择模型」只看到转圈，弹层里一个模型都没有；聊天页的模型胶囊一直显示「选择模型」。
- 顶栏显示「已连接」，会话列表、聊天、发消息都正常，所以看起来不像断网。
- 主机自己的 Web UI 能选模型，只有 App 不行。

## 根因

DSH 0.2.3 把模型目录从 session controller 搬到了 settings controller，**响应结构完全没变，只是接口名变了**：

| 主机版本 | 接口 | 说明 |
| --- | --- | --- |
| 0.2.2-rc.1 及更早（App 内置引擎） | `POST /api/session/modelCatalog` | dsh-go 1.7.1 只会这个 |
| 0.2.3+ | `POST /api/models/catalog` | Web 端 `ctx.remote.models.catalog()`；旧名直接 HTTP 404 |

旧接口在新主机上返回 404（body 是 `not found`），客户端把它当普通错误，目录永远拿不到。
响应形状没变，所以 DTO 不用改：`{default, routableProviders, groups, failures}`，
`groups[].models[].reasoning = {efforts, defaultEffort, minimum?}`。

`session/selectModel` **没有**搬家，参数仍是 `{request: {sessionId, provider, model, reasoningEffort?}}`；
0.2.3 的返回值只有 `{selected}`（没有 `defaultSave`），客户端本来就把它当可选字段。

## 怎么快速确认（不用手机，本机就能查）

### 1. PowerShell：直接问主机要目录

Pocket 代理默认在 `3081`；局域网且 `lanAuthEnabled=false` 时不用 PIN，公网入口要 `?token=<entry.json 里的 publicPin>`。

```powershell
$base = 'http://127.0.0.1:3081'          # 公网就换成 https://xxx.trycloudflare.com/?token=<PIN>
$login = Invoke-WebRequest "$base/" -MaximumRedirection 0 -SkipHttpErrorCheck -SessionVariable s
foreach ($ep in 'session/modelCatalog','models/catalog') {
  $body = '{"type":"client-request","rpcId":"00000000-0000-4000-8000-000000000001","method":"' + $ep + '","payload":{"args":{}}}'
  $r = Invoke-WebRequest "$base/api/$ep" -Method Post -WebSession $s -ContentType 'application/json' -Body $body -SkipHttpErrorCheck -TimeoutSec 30
  "$ep -> $($r.StatusCode) $($r.Content.Length)B"
}
```

判读：`session/modelCatalog` 404 + `models/catalog` 200（约 140 KB / 21 个渠道）＝ 主机是 0.2.3+，客户端必须走新接口。

### 2. Dart：走 App 自己的 dsh_client（最接近真机路径）

```dart
final conn = DshConnection(Uri.parse('http://127.0.0.1:3081'));
final client = DshClient(conn);
await conn.loginViaProxy();            // 公网时传 pin:
await client.mux.ready(timeout: const Duration(seconds: 20));
final catalog = await client.listModels();   // 1.7.2 起会自动回退
print('${catalog.groups.length} groups, default=${catalog.defaultSelection?.model}');
```

在 `app/` 目录里用 `dart run tool/xxx.dart` 跑临时脚本即可（测完删掉，别把带 print 的探针留在仓库里，`flutter analyze` 会报 `avoid_print`）。

### 3. 主机源码里找接口名（下次再搬时最快）

```powershell
# 可用接口清单（descriptor 表）
Select-String -Path 'C:\Users\FF\AppData\Roaming\npm\node_modules\@deepseek-ai\dsh\node_modules\@deepseek-ai\dsh-api-settings-controller\lib\typert.host.js' -Pattern "'models/catalog'"
# Web 端模型选择器调用的是哪个接口
Get-Content 'C:\Users\FF\AppData\Roaming\npm\node_modules\@deepseek-ai\dsh\node_modules\@deepseek-ai\dsh-client-ui-model-selection\src\client\catalog.ts'
```

## 2026-12-08 实测证据

- 主机：`@deepseek-ai/dsh` 0.2.3-alpha.4（`package.json` 时间 2026-12-07 01:21），Pocket 插件 2.13.3，入口 `http://192.168.5.66:3081`。
- 直连 3080 与经 Pocket 3081、公网 trycloudflare 三条路结果一致：
  - `session/modelCatalog` → HTTP 404 `not found`（App 客户端 6 ms 抛 `DshHttpException(404)`）
  - `models/catalog` → HTTP 200，140,535 B，21 个 channel group，约 32–180 ms
- `session/selectModel` 用不存在的模型试探 → `session/model-unavailable`，说明 0.2.3 仍然接受原来的参数格式。

## 修复（1.7.2）

| 位置 | 改动 |
| --- | --- |
| `packages/dsh_client/lib/src/session_api.dart` | `listModels()` 先走 `session/modelCatalog`，404 / 方法不允许时改走 `models/catalog`；成功后在本连接内记住，后续不再探测 |
| `packages/dsh_client/lib/src/background_session_read.dart` | 新增 `BackgroundListKind.modelsCatalog('models/catalog')`，后台 isolate 读与解析同样支持 |
| `packages/dsh_remote/lib/src/carrier/tunnel_carrier.dart` | `harnessRemoteAllowlist` 放行 `models/catalog`（中继客户端本地白名单） |
| `app/lib/state/models_state.dart` | 0.2.3 的 `llm/models-updated`、`credentials/record-updated` 也触发目录刷新（旧的 `llm/adapters-updated`、`credentials/reference-updated` 仍在） |
| `packages/dsh_client/test/model_catalog_endpoint_test.dart` | 5 条测试：0.2.2 正常、0.2.3 回退、记住选择、业务错误不回退、回退也失败 |

判断「接口搬了」的条件只认：HTTP 404，或中继的 `METHOD_NOT_ALLOWED` / `gateway/endpoint-not-found` / `gateway/method-not-allowed`。
业务错误（如 `gateway/internal`、`session/model-unavailable`）**不能**触发回退，否则会把真实故障吞掉。

## 验收

```powershell
# 1) 客户端单测
cd D:\android-build\dsh-go\src\packages\dsh_client
& 'D:\android-build\flutter-dl\flutter\bin\dart.bat' analyze
& 'D:\android-build\flutter-dl\flutter\bin\dart.bat' test test\model_catalog_endpoint_test.dart

# 2) App 侧（widget 测试必须给 CJK 字体，否则所有用例 load 失败）
cd D:\android-build\dsh-go\src\app
$env:DSH_TEST_FONT_DIR='D:\android-build\testfonts'
& 'D:\android-build\flutter-dl\flutter\bin\flutter.bat' analyze --no-pub
& 'D:\android-build\flutter-dl\flutter\bin\flutter.bat' test --no-pub test\chat\model_selection_scope_test.dart test\state\wave7_real_http_cache_test.dart

# 3) 真主机（可选）：用上面的 PowerShell / Dart 探针确认 21 个渠道
```

## 踩坑记录（都是这次实际遇到的）

1. **不要对 `packages/dsh_remote` 跑 `dart format`。** 该包的 `analysis_options.yaml` include `package:lints/recommended.yaml`，本机 `dart` 解析不到就退回 80 列，会把整个 `tunnel_carrier.dart`（455 行）重排。被重排后 `git checkout --` 还原、只保留手改的两行。
2. **`dart test` 会改 `packages/dsh_client/pubspec.lock`。** 提交前 `git checkout -- packages/dsh_client/pubspec.lock`；`app/pubspec.lock` 同理，构建后要还原。
3. **App widget 测试需要 `DSH_TEST_FONT_DIR`。** Windows 上没有 `/usr/share/fonts/noto-cjk`，不设会报 `Test font missing`，所有 `flutter test` 全部 load 失败（不是代码坏了）。本机字体在 `D:\android-build\testfonts`。
4. **Pocket 代理在 dsh 刚重启后可能短暂返回 503**（「无法完成登录握手」），等几秒或重试即可，别当成接口问题。
5. **只改客户端不够。** 中继（DSH Remote）走客户端 allowlist，`models/catalog` 不加进去就只有 Pocket/直连能好。
6. **别把 404 当唯一判据。** 中继的拒绝是 `METHOD_NOT_ALLOWED`（业务码），同样要回退；反过来，`gateway/arguments-invalid` 这类说明参数发错了，回退会掩盖 bug。

## 备注

- 客户端内置引擎仍固定 `0.2.2-rc.1`（`runtime/build-runtime.sh` 的 `DSH_VERSION`），所以本地模式继续走旧接口；这次改动只影响连到新主机的场景。
- 上游 dsh-Go 目前（2026-12-08，upstream/main 198ecccd9）仍只认 `session/modelCatalog`；下次合并上游要保留本改动，别被覆盖。
