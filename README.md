# Daytoon

**把今天，画进日历里。**

Daytoon 是一本会画画的小日记：上传今天或这一周拍下的照片，把它变成一张卡通贴纸，贴进月历；点开任何一格，就能看到那一天的封面、照片和当时写下的文字。

- **Local-first** · 日记和照片都留在自己的浏览器里
- **写给自己看的** · 没有账号、关注数或点赞
- **MoonBit 驱动** · 日期计算、领域规则、状态与界面标记都由 MoonBit 编写并编译到 JavaScript；浏览器脚本只做平台适配

> 当前是正在搭建的 Daytoon 项目：从一块空白仓库开始，十个有内容的提交会依次把日历、编辑器、卡通封面、AI 插画和检索带进来。

## 本地运行

需要 [MoonBit CLI](https://www.moonbitlang.com/download/) 与 Node.js 20+。

```sh
npm run build     # MoonBit (JS target) → web/vendor/daytoon.js
npm start         # build then serve at http://127.0.0.1:4173
```

其他命令：

```sh
npm run check     # moon check --target js --deny-warn
npm test          # MoonBit unit tests
npm run serve     # serve without rebuilding
```

## 结构

```text
app/              MoonBit 应用层，导出浏览器调用的函数
web/              静态前端：设计系统、启动脚本与品牌素材
scripts/          无依赖的构建与静态服务脚本
README.md
```

产品气质是暖色纸张、铅字与手绘贴纸：一点独立杂志的编辑感，一点旧手帐的铅笔味。没有仪表盘、没有需要联网才能打开的核心功能。

