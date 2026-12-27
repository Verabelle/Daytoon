# Daytoon

**把今天，画进日历里。**

Daytoon 是一本会画画的小日记：收下一张今天或这一周拍的照片，给它配一张卡通贴纸，贴进月历；点开日历上的任何一格，那一天的封面、照片、心情和文字就在旁边摊开。

项目用 **MoonBit** 编写并编译到 JavaScript。日期计算、领域规则、状态机、校验和全部界面标记都在 MoonBit 里；浏览器脚本只负责 DOM 事件、IndexedDB、图片编码和可选的 AI 请求这些平台能力。

![Daytoon 月历桌面端](docs/screenshots/calendar-desktop.png)

## 现在可以做什么

- **一本手绘月历**：周一开头的月历、上/下月与回到今天、每日封面贴纸、每周小结丝带、月度日记数与最常出现的心情。
- **每日日记与每周小结**：写标题、正文、选心情；空白日期可以直接开写，同一周可以另留一页周记；支持修改与二次确认删除。
- **照片**：点击或拖入 JPG / PNG / WebP，单张不超过 **200 MB**、每篇最多 6 张；上传时会在本机缩到 960 px 内并重新编码（通常只有几十到几百 KB），不保留 EXIF；第一张是主图，可换主图或移除。
- **离线贴纸衣柜**：8 枚原创手绘贴纸（奶茶、咖啡、甜点、小花、猫猫、书、日落、下雨）。按标题/正文猜一个主题，也可以手动切换；不需要任何 API Key。
- **可选的 AI 漫画**：在设置里启用并填入自己的 OpenAI Images Edits 兼容接口后，点「用 AI 再画一张」会把主图变成新的手绘封面。默认关闭，关闭时不会发出任何 AI 请求。
- **本地优先**：日记、照片与设置存在浏览器 IndexedDB（`daytoon-db`）里，刷新后还在；没有账号、没有后端、没有分析脚本，也不加载任何外部字体或图片。
- **搜索**：按钮、`/` 或 `Ctrl/⌘ + K` 打开纸质搜索面板，搜标题、正文、日期或心情；支持 `↑↓` 选择、`Enter` 跳到另一月的对应日记。
- **备份与迁移**：设置里可以把「自己的手帐」导出成一个 JSON，清空后导回。备份不包含示例手帐、AI 设置或 API 密钥；导入按日期合并，较新的版本胜出，坏文件不会改到本机数据。

第一次打开会先摊开一本**示例手帐**——都是带「示例」标记的演示内容，点「清空示例，开始写我的」就会让日历回到属于你的空白。清空后刷新不会再次塞入示例。

## 本地运行

需要 [MoonBit CLI](https://www.moonbitlang.com/download/)（开发和验证版本 `0.1.20261218`）和 Node.js 20+。

```sh
npm install
npm run build     # MoonBit → JavaScript，产物在 web/vendor/daytoon.js（不入库）
npm start         # 先 build，再打开 http://127.0.0.1:4173
```

- Windows 下 `npm run build` 会使用 `%USERPROFILE%\.moon\bin\moon.exe`；装在别处时设 `MOON_EXE` 指向可执行文件。
- `npm run serve` 只启动静态服务器（需要已经 build 过）。
- 页面是纯静态站点；也可以把 `web/` 交给任何静态文件服务器。

其他检查：

```sh
npm run check     # moon check --target js --deny-warn
npm test          # MoonBit 单元测试（core + app，共 18 个）
npm run test:e2e  # 先 build；需要 Chrome/Edge，或 CHROME_PATH 指向浏览器
```

`test:e2e` 使用仓库自带的 `playwright-core` 和本机 Chrome，启动自己的静态服务器和一个本地 mock Images Edits 服务，不访问外网。覆盖月历/每日 CRUD/删除确认/周记、照片上传/离线贴纸/AI 请求/隐私导出、搜索键盘操作/清空全部/坏备份/恢复。需要重新生成 `web/vendor/daytoon.js` 时先跑 `npm run build`。

## 可选的 AI 漫画

默认完全离线。想用 AI 时，在右上角**设置 → AI 漫画**中：

1. 打开「启用 AI 漫画」。
2. 填完整的 Images Edits 地址，默认 `https://api.openai.com/v1/images/edits`；模型默认 `gpt-image-1`；填自己的 API 密钥；画风提示词可改。
3. 保存后，在带主图的编辑页点「用 AI 再画一张」。

请求是**浏览器直连**你填写的地址：`POST` 一个 `multipart/form-data`，字段为 `model`、`image`（主图的正方形 PNG）、`prompt`、`n=1`、`size=1024x1024`，头里是 `Authorization: Bearer …`。服务需要兼容 Images Edits 并允许浏览器跨域访问（CORS），可能会计费。Daytoon 不代理、不重试、不记录密钥。

只有主图离开设备；标题、正文、心情、其他照片都不在请求里。返回的 `data[0].b64_json` 会在本机变成 768 px 内的 WebP 封面。密钥与 AI 设置保存在浏览器的本地状态里（**未加密**，请只在自己的设备上使用），永远不会写进手帐备份。遇到 401/403、429、超时、跨域或返回格式不合法，会保留原封面并给出可读的中文提示。

> 离线封面是原创贴纸主题，不假装是从照片识别生成的；真正由你的照片生成的卡通封面来自你明确触发的那次 AI 请求。

## 截图

| 编辑页 | 搜索 |
| --- | --- |
| ![Daytoon 编辑页](docs/screenshots/editor-desktop.png) | ![Daytoon 搜索](docs/screenshots/search-desktop.png) |

<p align="center">
  <img src="docs/screenshots/calendar-mobile.png" alt="Daytoon 手机端月历与当天详情" width="320">
</p>

截图使用示例手帐，在 2026-12-26 12:00（Asia/Shanghai）由仓库测试脚本的同一 Chrome 渲染。

## 数据放在哪

- **IndexedDB**：`daytoon-db` 数据库的 `kv` 仓库存一条 `snapshot`，是一个 JSON。里面是 `entries`（每篇日记/周记）与 `ai`（AI 偏好与密钥）。照片、封面以数据 URL 放在条目里；不依赖任何云盘。
- **备份**：`daytoon_export_json()` 导出的包只有 `version` 与 `entries`，其中只包含 `is_demo=false` 的条目；照片、封面随条目一起走。`ai`、`apiKey`、API 地址、示例手帐不会出现在包里。
- **导入**：MoonBit 的 `core.decode_snapshot` 会先校验整个包（结构、版本、日期、类型、周记的周一锚点、照片上限等）；通过后按 `(kind,date)` 合并，只有导入版本的 `updated_at` 更新才替换，平手保留本机。失败不会破坏现有数据。
- **清空**：设置里的「清空全部手帐」要先在确认框里确认，确认后清空 IndexedDB 快照并保持为空；再次刷新不会自动恢复示例，只有你点「先翻翻示例手帐」才会载入示例。

## 项目结构

```text
moon.mod                  MoonBit 模块配置（JS 目标）
app/                      MoonBit 应用层：状态、动作、视图、演示内容、浏览器导出
  state.mbt               AppState / EditorState / 设置与选择
  actions.mbt             boot、dispatch、保存、删除确认、导出/导入、AI 请求触发
  view_shell.mbt          刊头、月历、选中日子详情、空状态
  view_modals.mbt         编辑器、设置、搜索、确认框
  studio_bridge.mbt       照片、离线贴纸衣柜、AI 请求负载
  demo.mbt                示例手帐
  state_wbtest.mbt        应用状态机测试
core/                     MoonBit 纯领域：日期、条目、统计、搜索、校验、快照编解码与 16 个测试
web/
  index.html, app.css     静态壳与纸张设计系统
  boot.js                 浏览器事件与焦点/状态衔接
  platform.js             IndexedDB、图片归一化、下载、AI fetch、错误映射
  assets/                 原创 logo、标题字、8 枚贴纸与 7 枚示例插画
tests/e2e.mjs             3 段真实浏览器回归（Playwright + 本地 mock AI）
tests/fixtures/           两张小图 + mock 的 AI 封面
scripts/build.mjs         MoonBit 构建 + 产物复制
scripts/serve.mjs         零依赖静态服务器
docs/BRAND.md             品牌色、字体、贴纸风格
docs/ARCHITECTURE.md      MoonBit 与应用边界、数据流与取舍
docs/screenshots/         README 截图
```

更细的边界、状态机、存储和 AI 契约在 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)；配色和插画规范在 [docs/BRAND.md](docs/BRAND.md)。

## 提交记录

这个仓库从空仓库开始。最初的十个功能与发布提交按依赖顺序叠加，之后的改动继续沿用同样的格式；每个提交都有 header、正文与 `Refs` / `Verified` 页脚：

| # | Commit |
| --- | --- |
| 1 | `chore: scaffold MoonBit app and paper design system` |
| 2 | `feat(domain): add calendar math and diary entry rules` |
| 3 | `feat(calendar): render illustrated month spread and day details` |
| 4 | `feat(editor): write, edit and delete illustrated diary pages` |
| 5 | `feat(storage): persist the hand-book locally with IndexedDB` |
| 6 | `feat(photos): add private photo uploads and illustrated sticker covers` |
| 7 | `feat(ai): add opt-in AI cover generation and studio settings` |
| 8 | `feat(search): add local full-text search with keyboard navigation` |
| 9 | `feat(backup): add portable JSON export and privacy-safe merge import` |
| 10 | `test(release): add browser regression suite and launch documentation` |
| 11 | `feat(photos): raise the per-photo upload limit to 200 MB` |

功能范围取舍：不做账号、云同步、社交或提醒；只保存一台设备上自己写给自己的小日记。离线贴纸替代了不现实的本地生图模型，真正的照片→卡通由可选的 Images Edits 调用完成。

## 设计

暖纸色、墨紫宋体、珊瑚色铅笔、蜜色和纸胶带，配一个像手帐里贴纸的图标系统。风格是独立杂志的编辑感加一本用过很久的手帐，不是数据仪表盘。响应式布局在手机收起导航文案、缩小日历、把详情放到月历下方；偏好减少动效时所有过渡都会停用。完整色板、字体栈和插画原则见 [docs/BRAND.md](docs/BRAND.md)。
