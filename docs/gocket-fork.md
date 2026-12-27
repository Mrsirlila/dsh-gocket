# gocket fork：Pocket 与 Root 的固定约定

本仓库是 [ccch1mneyyy/dsh-Go](https://github.com/ccch1mneyyy/dsh-Go) 的 fork（`Mrsirlila/dsh-gocket`，分支 `gocket`）。
相对上游我们长期维护两件事：**DSH Pocket 主机**（局域网 / Tailscale / 公网连自己的电脑）与**用 root 代替无障碍**（AI Shell 与手机操控）。
每次跟上游合并都必须把它们带回来，本文就是这个检查单。改动这两块功能时先读这里。

## 跟上游的关系

| 项 | 值 |
| --- | --- |
| origin | `https://github.com/Mrsirlila/dsh-gocket` |
| upstream | `https://github.com/ccch1mneyyy/dsh-Go` |
| 分支 | `gocket`（交付分支**兼默认分支**；`main` 只是上游镜像，不要直接在上面改） |
| 更新源 | `app/lib/update/update_config.dart` 的 `const updateRepo = 'Mrsirlila/dsh-gocket';` |

### 版本号规则

上游发 `vX.Y.Z` 时，我们发 **`X.Y.(Z+1)`**（例如上游 1.4.1 → 我们 1.4.2；上游 1.5.0 → 我们 1.5.1）。

当前基线：上游 main（`8d197d8a9`，2026-12-28，2 个提交）已并入 **2.3.5**。
上游这次没有抬版本号（`app/pubspec.yaml` 仍是 2.3.3+1）；fork 主动跳到 **2.3.5**（`2.3.5+1` / `> dsh-go 2.3.5`）：
main 上这两笔大概率会作为上游 2.3.4 发布，fork 保持 +1。两笔：`2fd1604f8` Revert external issue forms from #162 (#4531)
（删 `.github/ISSUE_TEMPLATE/{bug,config,feature}.yml`）；`8d197d8a9` fix(runtime) (#4556)：修移动端长任务 / 安装 / 后台恢复时的本机引擎重启
（Android runtime、iOS Runner、`mux.dart`、诊断与回归测试）。34 个文件 +519/−295，**零冲突**（`git merge-tree` exit 0，自动合并）。
合并后 `HostKind.pocket` 接线仍在（`connection_state.dart` 3 处等），Pocket 主机卡/`pocketAddHost` 不受影响。上游 `mux.dart` 新增
`waitingToRetry`，`connection_state.dart` 的回到前台 kick 只在 retry-timer 等待时才调 `reconnect()`；Pocket 的 `_watchMux` 只订阅 `client.mux.states`，无影响。
自检：l10n `--check` 115 parts / 12031 keys；guide_sync 40 files；`flutter analyze --no-pub` No issues（30.2s）；
测试 `flutter test --no-pub test/remote test/phone/android_shell test/diagnostics/diagnostics_markdown_test.dart test/diagnostics/phone_diagnostics_test.dart test/engine/linux_section_test.dart test/runtime/android_background_turns_test.dart`
→ `+651 ~19 -36`（36 = relay_credit 1 + bootstrap 15 + golden 20，与 2.3.4 完全同一组、无新增失败）；`packages/dsh_client` 的 `mux_generation_history_test.dart` 8/8 通过
（跑前需在该包内 `flutter pub get` 并还原 `pubspec.lock`）。`py tooling/build_number.py` → 12280234；`build-gocket-235.bat` 285.7s，APK 246480870 字节，SHA-256 `3AF3D3348C123D4E3DC68576B2ACE19FE906FFC452F8FDA502CACC667CC21F33`。

此前上游 `v2.3.3` 的 main（`9a2c6fe1f`，2026-12-25，31 个提交）已并入 **2.3.4**。
本次冲突 32 处：5 处版本行（→ 2.3.4+1 / `> dsh-go 2.3.4`）、16 张 remote golden，以及 11 个文件：
`PhoneAndroidShell.kt`、`AndroidShellController.kt`、`ShellLink.kt`、`ShellRootBackend.kt`、
`android_shell_channel.dart`、`android_shell_page.dart`、`host_switcher.dart`、`remote_screen.dart`、
`settings_screen.dart`、`android_shell_channel_test.dart`、`remote_widgets_test.dart`。
上游本轮自带 `#4065` 的 Root 基建（`app/android/.../root/RootAccessGate.kt` 等，root 由 `host-root` 插件门控），
与 fork 自研的 root 通道正面相撞。解决：**root 的 Kotlin / Dart 实现取上游**（`ShellRootBackend` 改为
`RootProcess::startSu` + `RootCommands.appProcessFor` + `ShellLink.root(...)`，30s 初始探测超时、`uid == 0` 身份校验、
`rootPluginRequired` / `rootCancelled` / `rootStartFailed` 等错误码），fork 的「Root 开关」继续生效：
`PhoneControl.kt` 的 `shellLazy` 显式给 `AndroidShellController` 传
`rootUnlocked = { RootAccessGate.get(app).isUnlocked() || (rootEnabled() && rootScreen.available()) }`（`refreshRootUnlocked` 同理），
`setRootEnabled(false)` 时调 `revokeRootShell()`。fork 的 `RootScreenDriver`（手机操控 root 驱动，替无障碍）、
`setRootEnabled` IPC、两处开关 UI、`phoneRoot*` 文案原样保留（见下面 Root 章节）。
l10n 撞了 2 个 key（fork `android_shell_*.arb` 与上游 `root_*.arb` 都有 `androidShellRootHint` /
`androidShellRootAvailable`）：删 fork 的这两行（上游页面用上游语义），`l10n_merge` 后 115 parts / 12031 keys。
`remote_screen`：采用上游新的统一主机布局（顶部 `_AccountCard`、扫码卡、`_RelayHostsSection`(unmergedRelays)、
`_ComputersSection(onUse:)`），fork 的 Pocket 段放在 `_ActiveCard` 之后，`_PocketRow` 保留；fork 的 `_RemoteSection` 删除。
`host_switcher` 保留 pocket 行 + 用 `unmergedRelays`；`settings_screen` 保留 fork 的 Root 开关行并加上游 `nativeSettingsItems(['phone'])`。
`ssh_host_read_recovery_test` 因 Pocket 卡加高、`scrollUntilVisible` 后 tile 中心仍在屏外，tap 前补了 `ensureVisible`。
测试 `+625 ~19 -36`（36 = relay_credit 1 + bootstrap 15 + golden 20）；golden 取 fork 侧，
本轮上游 UI 改版后 20 张失败（drawer_ssh 4 / host_sheet 2 / remote_* 12 / ssh_form_* 2 等），需在 CI 重渲染。
`flutter analyze --no-pub`：No issues（134.0s）；guide_sync：40 files；`py tooling/build_number.py` → 12251837；
`build-gocket-234.bat` 399.7s，APK 246478295 字节，SHA-256 `647367DC843ED451E02B9FF43512D1488DE78A728175FC53EA02C4DF501D80D5`。

此前上游 `v2.1.2` 的 main（`f5fd6e51f`，2026-12-19，22 个提交）已并入 **2.1.3**。
本次只剩 6 处冲突：5 处版本行 + `README.md`。上游把 README 改成七语种（默认英文
`README.md`，中文 `README.zh.md`，另有 en/ja/ru/ko/es）；fork 已把这 7 份里的
`ccch1mneyyy/dsh-go` 链接换成 `Mrsirlila/dsh-gocket`、去掉官网下载入口（`cd dsh-gocket`），
「衍生发布」那行保留原作者链接。上游新增 ja/ru/es/ko 四语种，fork 私有的 54 个 key
（pocket 41 / phone 7 / android_shell 5 / search 1）缺这四个语的翻译，l10n_merge 会报 216 条错：
已补 `pocket_{ja,ru,es,ko}.arb` 新文件，并把缺的 key 加进 phone/android_shell/search 的四语文件。
`l10n_merge` 需带 `FLUTTER` 且带代理（gen-l10n 会 `dart pub get`），`flutter test` 的 sqlite3
build hook 首次也要代理下载；但**代理 env 会让测试里本机 HTTP 全挂**（`HttpException: Connection
closed before full header was received, uri = http://127.0.0.1:…`），warm 之后跑测试要去掉
`HTTP_PROXY/HTTPS_PROXY`。测试 `+575 ~19 -33`，仍是那几组既有噪声。

此前上游 `v2.1.0` 的 main（`24f426df8`，2026-12-17，35 个提交）已并入 **2.1.1**
（中间跨 1.9.1 / 1.9.2 / 2.0.0）。本次冲突 26 处：5 处版本行、`README.md`、8 个 Dart 文件、
12 张 remote golden。上游新增 `HostKind.computer` 与 `_ComputersSection`，与 fork 的
`HostKind.pocket` 并存：`HostKind { local, ssh, relay, pocket, computer }`，`HostRef.pocket` /
`HostRef.computer`、decode、`hostLabel`、`hostLinkProvider`、`hostNameProvider`、`notify_state`、
`island_gate`、`host_status`、`host_switcher` 都是两边都留。

⚠ `_ComputersSection` 必须排在 `_RemoteSection` 之后：放前面会把「自建服务器 · 邮箱登录」
挤出首屏，4 个 remote 测试文件 15 条断言全挂（tap 落空）。12 张 golden 取 fork 侧，
合并后的新 UI 差异（host_sheet 29%）要在 CI 的 Render updated goldens 重渲染。

此前 `v1.9.0` 的 main（`94dec6671`，2026-12-13，52 个提交）已并入 **1.9.1**。
此前 `255c5b881`（1.8.3）与 `fb8cddb29`（1.7.4）均已并入。合并冲突集中在 5 处版本行、
`AGENTS.md` 与 `drawer_ssh*` golden；`session_api.dart` / `background_session_read.dart` /
`tunnel_carrier.dart` 三处，上游自带的 `models/catalog` 回退已覆盖我们的旧实现，一律取上游。

原因不是好看：`AppVersion` 按 semver 比较，`1.4.1-gocket.1` 这种预发布**永远小于** `1.4.1`。
只要本地版本低于官方版，`UpdateChecker` 就会继续问官方下载源并提示客户装官方包，而官方包签名不同、装不上。所以 gocket 标识只放在 Release 标题与 About 署名里，不进版本名。

构建时还要关掉官方更新源，只认自己的 Release：

```bash
flutter build apk --release --flavor arm64 --target-platform android-arm64 \
  --build-name <X.Y.Z> --build-number <tooling/build_number.py 的值> \
  --dart-define=DSH_APP_VERSION=<X.Y.Z>+<build-number> \
  --dart-define=DSH_UPDATE_MIRROR= --dart-define=DSH_UPDATE_FEED=
```

## Pocket 主机（必须一直保留）

Pocket 让手机直连装了 `dsh-pocket` 插件的电脑，三条线路（局域网 / Tailscale / 公网）自动切换。

### 要带回来的文件

- `app/lib/remote/pocket/pocket_host_config.dart`、`pocket_link.dart`
- `app/lib/ui/remote/pocket_host_form.dart`、`pocket_qr_scanner.dart`
- `app/lib/l10n/parts/pocket_zh.arb`、`pocket_en.arb`
- `app/test/remote/pocket_link_test.dart`、`pocket_qr_scanner_test.dart`

### 必须存在的接线

| 文件 | 内容 |
| --- | --- |
| `app/lib/state/hosts_state.dart` | `enum HostKind { local, ssh, relay, pocket }`、`HostRef.pocket`、`hostLabel` 的 pocket 分支、`HostsState.pocket` / `pocketById`、`pocketPrefsKey = 'remote_pocket_hosts'`、`savePocket` / `loadPocketSecrets` / `applyPocketEntry` / `removePocket` |
| `app/lib/state/connection_state.dart` | `pocketLinkFactoryProvider`、`hostLinkProvider` 的 `case HostKind.pocket`（含 `ref.listen(...?.mode)` → `retry()`）、`hostNameProvider` 与 `currentConnectionProvider` 的 pocket 分支 |
| `app/lib/ui/remote/host_switcher.dart` | 主机切换 sheet 要列 Pocket 主机（`hostsProvider.select((s) => s.pocket)`，空判 `ssh.isEmpty && pocket.isEmpty && relayHosts.isEmpty`） |
| `app/lib/ui/remote/remote_screen.dart` | 远程页**以 Pocket 为主**：第一张卡是 DSH Pocket（主机列表 + 添加行），DSH Remote 收进后面的「其他方式：DSH Remote」卡 |
| `app/lib/ui/web/dsh_web_launcher.dart` | `HostKind.pocket` 返回 `NoDshWeb(appL10n.pocketWebUnavailable)`，同时保留上游 relay 的 `RelayDshWeb` 支持 |
| `app/lib/ui/plugins/islands/island_gate.dart` | `HostKind.relay \|\| HostKind.pocket => false`（上游已把文件从 `state/` 移到 `ui/plugins/islands/`） |
| `app/lib/ui/remote/host_status.dart` | pocket 用 `AppIcons.computer` 与 `tint: 3` |
| `app/lib/state/notify_state.dart`、`read_list_identity.dart` | `HostRef.pocket(id)` / `ReadListIdentity.of(['pocket', host.id, epoch])` |
| `app/lib/state/system_entry_host.dart`、`app/lib/ui/web/web_home.dart` | 指向已删除 Pocket 主机的快捷方式要报「gone」 |
| `app/lib/ui/settings/settings_screen.dart` | 主机计数 `s.ssh.length + s.pocket.length` |
| `app/lib/ui/settings/index/spots.dart` | `Spots.pocketAddHost` 注册进设置索引与搜索 |
| `packages/dsh_client/lib/src/connection.dart` | `DshCookie.companions`（`header` 拼 `k=v`）与 `loginViaProxy({String? pin})`（PIN 换 launch token）；测试 `packages/dsh_client/test/proxy_login_test.dart` |

### 合并后自检

```bash
git grep -n "HostKind.pocket" app/lib | wc -l      # 应为十几处，不该是 0
git grep -n "pocketAddHost" app/lib                # Spots 与 add 行都在
(cd app && flutter test --no-pub test/remote/pocket_link_test.dart \
  test/remote/pocket_qr_scanner_test.dart test/remote/remote_widgets_test.dart)
```

## Root 权限（必须一直保留）

目标：**rooted 手机完全不用开无障碍**就能读屏、点按。三条链路各自独立，别互相替代。

### 1. AI Shell 的 root 后端

`app/android/app/src/main/kotlin/io/github/ccch1mneyyy/dsh_app/phone/shell/`：

- `ShellRootBackend.kt`（2.3.4 起用上游实现，fork 自研版已被替换）：`RootProcess::startSu` 走 `su -c` 起
  `RootCommands.appProcessFor(AndroidShellMain)`；`ShellLink.root(process, initialProbeTimeoutMs)`；30s 初始探测超时、
  `uid == 0` 身份校验、stderr 独立排空，错误码 `rootPluginRequired` / `rootCancelled` / `rootStartFailed` / `rootTimeout` / `identityChanged`。
  `status()` 报 `available` / `connected` / `starting`；`available` = `rootUnlocked()`。
- `ShellLink.kt`：上游 `ShellLink.root(process, initialProbeTimeoutMs)`（backend 名 `"root"`，带 `initialProbeTimeoutMs`、`uid` 校验）
- `ShellProtocol.kt` 的 `validUid`：`"root" -> uid == 0`（上游与 fork 都有，合并后保留）
- `AndroidShellController.kt`：2.3.4 起为上游结构——`internal constructor(context, rootUnlocked, refreshRootUnlocked, includePlatformBackends=true, onChanged)`；
  backend 接受 `"root"`；`status()` 多报 `rootUnlocked`；`configure` / `acquire` / lease 校验 `refreshRootUnlocked()`；`revokeRoot()`、`connection()` / `cancel()` / `cancelAll()` 的 root 分支。
- `PhoneAndroidShell.kt`：授权判断改 upstream 的 `ShellProtocol.validUid(backend, uid)`，grant key 改为 `"$GRANT:$backend:$uid"`
- **fork 的独立 root 开关绑定**（务必保留）：`PhoneControl.kt` 的 `shellLazy` 传
  `rootUnlocked = { RootAccessGate.get(app).isUnlocked() || (rootEnabled() && rootScreen.available()) }`，`refreshRootUnlocked` 同理；
  `setRootEnabled(false)` → `revokeRootShell()`。这样 rooted 手机 + Root 开关开（默认 true）→ AI Shell 的 Root 后端照样可选，不需装 host-root 插件。
- `app/lib/phone/android_shell_channel.dart`、`app/lib/ui/phone/android_shell_page.dart` 取上游（`rootUnlocked`、`root.available/connected/starting`、`androidShellRootBackend` 等 key）。

### 2. 手机操控的 root 驱动

- `app/android/app/src/main/kotlin/io/github/ccch1mneyyy/dsh_app/phone/root/RootScreenDriver.kt`：实现 `PhoneDriver`，用 `uiautomator dump --compressed` 读屏（XML → `UiNode` 树，交给 `ScreenFormat.format` 复用同一套文本与安全标记），用 `input tap|swipe|text|keyevent` 点按，`monkey` 启动 App，`dumpsys` 取前台包名
- `PhoneControl.kt` 的 `driverForTask` MAIN 分支：`return PhoneRegistry.mainDriver ?: rootScreen.takeIf { rootEnabled() }`
- `PhoneControl.testScreen()` 里 driver 身份判定要用 `(PhoneRegistry.mainDriver ?: rootScreen) === driver`

root 模式的边界（不要承诺更多）：只读一屏不翻页、没有截图与 OCR、没有悬浮层；后台屏 / 不打扰仍要无障碍。

### 3. 开关（两个地方都能关）

- 原生偏好 `dsh_phone` / `rootEnabled`（默认 `true`）：`PhoneControl.rootEnabled()` / `setRootEnabled()`，`captureStatus()` 返回 `root: {enabled, su, available}`
- 原生 IPC：`PhonePlugin.kt` 的 `"setRootEnabled"`
- Dart：`PhoneStatus.rootEnabled` / `rootAvailable` / `rootSu`、`PhoneChannel.setRootEnabled(bool)`
- 界面：`app/lib/ui/phone/phone_control_screen.dart` 的 `RootSwitchRow`（手机操控页顶部第一张卡）；`app/lib/ui/settings/settings_screen.dart` 设置首页「能力」分组的「Root 权限」行（没有 `su` 时置灰并说明原因）
- 文案：`app/lib/l10n/parts/phone_{zh,en}.arb` 的 `phoneRootTitle` / `phoneRootOn` / `phoneRootOff` / `phoneRootNoSu`，以及 `phoneControlNeedsAccessibility`（「还差一步：打开无障碍或给 root」）

关掉开关后 `driverForTask` 只返回无障碍驱动，UI 与状态都跟着变；这是「自由开关」，不能做成只读展示。

## 跟上游合并的固定流程

```bash
cd <repo>
# 1) github.com 直连经常不通，走本地代理抓
git -c http.proxy=http://127.0.0.1:7897 -c http.version=HTTP/1.1 -c http.postBuffer=524288000 \
    fetch --no-tags upstream "+refs/heads/main:refs/remotes/upstream/main"
git rev-list --left-right --count HEAD...upstream/main
# 2) 备份
git branch -f backup-gocket-pre-<commit> HEAD
# 3) 合并，逐个解冲突（版本行、remote_screen.dart、dsh_web_launcher.dart 是常客）
git merge --no-commit --no-ff upstream/main
# 4) 版本行：app/pubspec.yaml 与 4 个 guide（见下）
# 5) 文案
py app/tool/l10n_merge.py        # 需要 FLUTTER=<flutter bin>/flutter.bat
# 6) 依赖：lock 里的 host 保持 https://pub.dev 原样，**不要**设 PUB_HOSTED_URL 指向镜像
#    也不要手动把 lock 里的 URL 换成镜像：host 一变 pub 就会把整份 lock 当无效重新解析，
#    于是 material_ui 从 1.9.0 升到 1.11.1，而 1.11.1 与 Flutter 3.47.7 不兼容
#    （tabs.dart: no named parameter 'horizontalDragGestureRecognizer'，构建直接挂）。
#    正确做法：走本地代理直连 pub.dev，让 --enforce-lockfile 生效
set HTTPS_PROXY=http://127.0.0.1:7897
(cd app && flutter pub get --enforce-lockfile)
# 7) 验证
(cd app && flutter analyze --no-pub)
(cd app && flutter test --no-pub test/remote test/phone/android_shell)
# 8) 构建（build_number = py tooling/build_number.py）
android-build 脚本见下
# 9) 交付后把 lock 还原
git checkout -- app/pubspec.lock
```

版本行一共 5 处，改漏会被 `guide_sync.py --check` 抓到：

- `app/pubspec.yaml` 的 `version:`
- `app/assets/skills/dsh-go-guide/README.md`、`app/assets/skills/dsh-go-guide/harmony-README.md`
- `docs/guide/README.md`、`docs/guide/harmony/README.md`

### 本地构建 APK（Windows）

`D:\android-build\build-gocket-<ver>.bat` 的固定形态：

```
set JAVA_HOME=D:\android-build\jdk-tmp\jdk17.0.20_10
set ANDROID_HOME=D:\android-build\sdk
set HTTPS_PROXY=http://127.0.0.1:7897
set HTTP_PROXY=http://127.0.0.1:7897
call D:\android-build\flutter-dl\flutter\bin\flutter.bat pub get --enforce-lockfile
call ... flutter.bat build apk --release --flavor arm64 --target-platform android-arm64 ^
     --build-name <ver> --build-number <code> --dart-define=DSH_APP_VERSION=<ver>+<code> ^
     --dart-define=DSH_UPDATE_MIRROR= --dart-define=DSH_UPDATE_FEED=
```

签名用 `signing/dsh-go-release.jks`（`keyAlias=dshgo`，证书 `CN=Mrsirlila dsh-Go`，SHA-256 `89880b38abca7b4d8772346aaf9fcf7b353fba03e95620cc568c986d1ee8b537`），`app/android/key.properties` 与 `local.properties` 不进仓库。**每次交付的包必须用同一把钥匙**，否则客户端装不上更新。

### 发布

客户下载地址永远是 `https://github.com/Mrsirlila/dsh-gocket/releases/latest/download/dsh-go-<ver>-arm64.apk`，App 内的「检查更新」也读同一个 Release（`updateRepo = 'Mrsirlila/dsh-gocket'`），所以每次发版必须三件套齐全：`dsh-go-<ver>-arm64.apk`、`SHA256SUMS`、`update.json`。

**默认分支是 `gocket`**（`main` 只作为上游镜像，不要去改）。这样 Actions 里能点到 `Build APK`，它的 `workflow_dispatch` 有 `publish=release`：会先用 `apksigner` 校验不是 debug 签名，再生成三件套，最后 `gh release create`。

⚠ `runtime=upstream` 在这棵树上**会失败**：上游 1.4.1 的 release APK 里 `manifest.json` 缺 `runtime/build-runtime.sh` 里 pin 的 38 个 `ohos-*.diff`，CI 报 `upstream runtime does not match this tree (engine patches missing: …)`。要跳过就用 `runtime=build`（自己构建 runtime，runner 上约 7 分钟）。

另外发布包走 `--no-companion`：`tooling/build-apk.sh` 在 release 模式下默认要 `app/assets/companion/whale-girl.zip` 或 `~/keys/dsh-go/companion-pack-whale-girl.zip`（licensed companion pack，不进仓库），缺了会直接 `die`。我们的包历来不带它，CI 里已显式加 `--no-companion`。

还有一步 `Install the NDK that tawcroot pins`：`runtime/tawcroot/build.py` 编 `libtawcroot.so` 时优先读 `ANDROID_NDK_HOME`，而 runner 镜像把它预设成自带的 NDK（版本对不上就报 `needs NDK 28.2.13676358`）。这一步既 `sdkmanager --install "ndk;28.2.13676358"`，也把 `ANDROID_NDK_HOME` 改写到刚装的目录。

**两条发版路都实测通过**（1.4.5）：

```
# A. Actions 一键（推荐）：ref=gocket，runtime=build，publish=release
#    tag 留空 = v<app/pubspec.yaml 的版本名>；notes 留空 = 一行默认文案
#    （想要详细更新说明就把 notes 填上，否则 update.json 里的 notes 只有一行）
gh workflow run build-apk.yml -f runtime=build -f publish=release

# B. 本机发版（不依赖 CI）：
#    1) 构建：build-gocket-<ver>.bat
#    2) pwsh -NoProfile -File D:\android-build\release-gocket.ps1 -Version 1.4.6 -NotesFile D:\android-build\notes-146.md
```

`release-gocket.ps1` 会先核对 `app/pubspec.yaml` 的版本号，对不上直接退出；重复跑同一个版本会覆盖旧资产。它用 `git credential` 里的 PAT，需要 `py` 与 `curl` 在 PATH。

同一个版本名重发时：Release 的 body 保留（走 `gh release upload --clobber`），但三件套会被新包替换，`update.json` 的 `version` 会带上新的构建号（`1.4.5+11280435`）。客户端只在版本**名**变大时才提示更新，所以同版本重发不会骚扰已装的用户。CI 产出的包比本机构建的小约 4 MB（runtime 由 CI 从源码构建，本机用的是 `runtime/out/` 里已有的那份），两个包签名相同、可以互相覆盖安装。


## 已知故障与排查笔记

- **「选择模型」一直转圈、选不了模型（主机 DSH 0.2.3+）**：模型目录接口从
  `session/modelCatalog` 迁到了 `models/catalog`（响应形状不变，`session/selectModel` 没搬），
  1.7.2 起客户端会自动回退兼容。复现命令、实测证据、验收与踩坑见
  `docs/maintenance/model-catalog-endpoint-migration.md`。

- **Pocket 内网连不上（手机在同一个 Wi‑Fi 下也不行）**：先看 `~/.dsh/dsh-pocket/settings.json` 的 `lanIpOverride`。2026-12-25 实例：PC 网卡 IP 从
  `192.168.5.66` 变成 `192.168.5.69`，插件里 2026-10-19 写死的 `lanIpOverride` 仍对外报 `.66`，`entry.json` 与手机保存的 `lanUrl`
  都是死地址；同时手机没有 Tailscale 网卡（`100.x` 超时）、插件 `publicUrl` 为 null，三条路全挂。处置：删掉 `lanIpOverride` 恢复自动选 IP
  （插件每次实时读 settings，无需重启；备份 `settings.json.bak-20261225`），再把手机 `flutter.remote_pocket_hosts` 里的 `lanUrl` 改到新 IP
  （force-stop 后用 root 改 shared_prefs）。`curl http://<PC-IP>:3081/dsh-pocket/entry.json` 应返回 200；连上后 `Get-NetTCPConnection -LocalPort 3081`
  能看到手机建立的 Established。别把 IP 写死，建议路由器 DHCP 保留。注意：手机里 `flutter.paired_computers` 的旧 LAN 地址也还是 `.66`（56067 没监听，未动）。

## 测试的已知噪声（不是回归）

- `test/phone/**` 的 golden：本机渲染与仓库 goldens 有约 1.36% 的基线差异，`git stash` 掉改动后同样失败 ⇒ 本地失败不代表改坏了，**不要** `--update-goldens` 把本机差异提交进去
- `test/remote/remote_bootstrap_test.dart`：需要 `sh`，Windows 上必挂
- `test/remote/relay_credit_test.dart`：合并卡布局与上游断言不一致（1.3.1 起就有）
- `test/remote/relay_logout_owner_test.dart`：`normal confirmed logout …` 与 `serial logout then same-server UI login …` 两条，在合并前的 `b5bba899b` 上同样失败（1.5.0 合并时对照过）
- `test/phone/phone_self_check_test.dart` 的一条：Windows 路径分隔符 `/` 与 `\` 的差异
