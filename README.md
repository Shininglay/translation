# PaperLens

PaperLens 是一个 macOS PDF 文献阅读翻译原型：打开 PDF，直接在阅读器里选中文字，然后在右侧翻译选中段落。

## 运行

```bash
swift run PaperLens
```

## 当前能力

- 打开本地 PDF 文件
- 支持多个 PDF 标签页，打开新 PDF 不会替换当前文档
- 在 PDF 里选中文字
- 右侧显示选中原文和译文
- 选中文字后自动翻译，可在右侧关闭
- 默认使用“百度免费”，不需要 API Key，更适合中国大陆网络
- 支持免费 Google Translate 公共接口
- 支持 MyMemory 免费接口
- 支持 LibreTranslate 公共或自托管接口
- 支持百度翻译通用文本翻译 API
- 支持 OpenAI、DeepSeek、通义千问、智谱 GLM、Kimi、SiliconFlow
- 支持自定义 OpenAI 兼容 Chat Completions API
- 支持本地 Ollama `/api/chat`
- 支持学术翻译模式和可编辑术语表
- 缩放、翻页、复制译文

## 翻译配置

百度免费：

- 默认翻译源
- 不需要 API Key
- 使用百度网页端当前的免费翻译接口
- 这是实验源，百度如果调整网页接口，可能需要跟着更新

海外免费：

- 不需要 API Key
- 先尝试百度免费，失败后尝试 Google 免费接口，再失败后自动切换 MyMemory 免费接口

Google 免费：

- 默认翻译源
- 不需要 API Key
- 使用非官方公共接口，适合快速试用，不适合重度稳定生产

MyMemory 免费：

- 不需要 API Key
- 免费服务通常有长度、频率和质量限制
- 如果原文语言选“自动检测”，应用会按英语文献处理

LibreTranslate：

- Endpoint: 例如 `https://libretranslate.com`
- 也可以填自托管服务，例如 `http://localhost:5000`
- API Key: 某些公开实例需要，自己本地跑通常不需要

百度 API：

- 选择“百度 API”
- AppID: 百度翻译开放平台应用的 AppID
- Secret Key: 百度翻译开放平台应用密钥
- 接口使用通用文本翻译 API，签名方式为 `appid + q + salt + 密钥` 的 MD5

OpenAI 官方接口：

- Endpoint: `https://api.openai.com/v1/chat/completions`
- Model: 例如 `gpt-4.1`
- API Key: 在右侧面板填写，只保存在当前运行中的内存里

常见 AI 翻译源：

| 服务 | Endpoint | 默认模型 |
| --- | --- | --- |
| OpenAI | `https://api.openai.com/v1/chat/completions` | `gpt-4.1` |
| DeepSeek | `https://api.deepseek.com/chat/completions` | `deepseek-v4-pro` |
| 通义千问 | `https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions` | `qwen-plus` |
| 智谱 GLM | `https://open.bigmodel.cn/api/paas/v4/chat/completions` | `glm-5.1` |
| Kimi | `https://api.moonshot.cn/v1/chat/completions` | `moonshot-v1-8k` |
| SiliconFlow | `https://api.siliconflow.cn/v1/chat/completions` | `Pro/zai-org/GLM-4.7` |

自定义 AI：

- 选择“自定义 AI”
- Endpoint 填服务商的 Chat Completions 地址
- Model 填服务商提供的模型名
- API Key 填该服务商控制台生成的密钥

学术翻译：

- 开启“学术翻译模式”后，AI 翻译会使用更严格的论文翻译提示词
- 术语表支持逐行填写，例如 `attention = 注意力机制`
- Google/MyMemory 这类普通翻译接口不一定会遵守术语表

本地 Ollama：

- Endpoint: `http://localhost:11434`
- Model: 例如 `qwen2.5:7b`

如果 Ollama 连接不上，先确认服务已经启动：

```bash
ollama serve
```

再确认模型已经下载：

```bash
ollama pull qwen2.5:7b
```

## Windows 版本

Windows/Electron 版本源码包在：

```text
windows-electron
```

压缩包输出在：

```text
dist/PaperLens-Windows-Electron-source.zip
```

在 Windows 上安装 Node.js LTS 后进入解压目录：

```powershell
npm install
npm run dist:win
```

安装器和便携版 `.exe` 会生成在 `release` 目录。

## 后续适合继续做的功能

- 选区截图 OCR，支持扫描版 PDF
- 翻译历史和术语表
- 左右双栏对照导出
- 快捷键浮窗
- 打包成 `.app` 并签名
