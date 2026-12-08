# Ashlight Godot 工程开发入口

本目录是 Godot 卡牌战斗原型，主场景为 `res://battle/Battle.tscn`；仓库外层同时存在其他引擎的历史内容，不混用其配置。

## 目录地图
- `battle/scripts/v2/`：战场接续、连击与倒计时规则。
- `battle/scripts/cards/`：卡牌数据、手牌交互与卡牌表现。
- `battle/scripts/units/`：单位、血条、状态与单位表现。
- `battle/scripts/rewards/`：本局成长、战后经验、选牌及百相。
- `data/`：卡牌、怪物、初始牌库和奖励 Resource 配置。
- `assets/`：运行时美术、字体与音效资源。
- `tests/`：正式自动检查，按具体测试场景运行。
- `docs/`：当前规则、实现说明与更新记录。
- `AgentScripts/`：已忽略的一次性工具与检查日志，禁止作为正式代码依赖。
- 仓库根目录 `Tools/godot/`：长期维护的验证工具，不在 Godot 资源根内。

## 工作约定
沿用用户的协作规则；保留其他协作者改动。小步修改，先读当前实现，不静默重构，不自动升级引擎。卡牌与怪物继续使用现有 Resource/.tres，不为统一格式改成 JSON。保留资源 UID。

短且明确的调整可直接实施；新系统或较长设计先复述理解并确认。讨论、已确认、已实现与待试玩必须区分。当前规则入口为 [当前规则](docs/当前规则.md)，不是历史聊天或旧更新日志。

## 验证
在仓库根运行：
`python Tools/godot/validate.py --godot "Godot控制台程序的绝对路径"`

单项可用 `--suite battle|counter|combo|aspects|aspect-edges|rewards`。详细说明见 [验证说明](docs/验证说明.md)。自动检查不能代替美术、输入与节奏的实际试玩；退出资源警告不得隐瞒。新增失败退出路径应验证退出码，不能仅检查日志中出现 PASS。

## Git
默认仅本地修改，不自动提交、推送或合并远端；上传由用户明确指示。需要交付时目标为 `card-data-tres`，切换、合并、推送前告知。只提交本次范围，不包含用户本地导出路径；不强推，不擅自合入 main。新增设计决策注明日期，失效规则标记作废并链接替代项。

