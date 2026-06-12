---
name: goframe
description: GoFrame 开发框架专属技能集。为 Go 语言开发者提供完整的框架使用指南，涵盖命令行管理、配置管理、日志、错误处理、数据校验、类型转换、缓存、模板引擎、数据库 ORM、I18n 等核心组件的最佳实践。包含项目工程化结构规范、开发模式指引及实战示例。在用户使用 GoFrame、goframe、gf、GoFrame 项目、RESTful API、gRPC 微服务时使用。
license: Apache-2.0
---

# 重要规范

## 工程开发规范

- 开发完整工程类型的项目（如 HTTP、微服务）时，需先安装 GoFrame CLI 开发工具，并使用 CLI 创建项目骨架，命令为 `gf init`。具体使用方式参考官方文档：<https://github.com/gogf/skills/tree/main/references> 中的「项目创建-init」。
- 在 GoFrame 工程规范中，由开发工具自动维护的代码文件（如 dao、do、entity 等）不允许手动创建或修改。
- 除非用户明确要求，否则不使用 logic 目录存放业务逻辑，而是直接在 service 目录下进行业务逻辑的封装和实现。
- 完整工程目录、代码封装与实现可参考官方示例：
  - HTTP 项目最佳实践：<https://github.com/gogf/skills/tree/main/examples/practices/user-http-service>
  - gRPC 项目最佳实践：<https://github.com/gogf/skills/tree/main/examples/practices/user-grpc-service>

## 组件使用规范

- 创建新方法或变量前先分析是否已在其它位置存在，尽量引用已有实现。
- 错误处理统一使用 gerror 组件，确保错误信息带完整堆栈以提供可追踪性。
- 调研新组件时，优先使用 GoFrame 已有组件，优先参考示例代码中的最佳实践。

# 参考资料与示例

- 完整开发资料（配置、日志、ORM、错误处理等）：<https://github.com/gogf/skills/tree/main/references>
- 实战示例代码（HTTP/gRPC 等）：<https://github.com/gogf/skills/tree/main/examples>
