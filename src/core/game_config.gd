class_name GameConfig
extends Object
## 全局设置（跨关卡保留）。联机期这些由房主的大厅设置决定。

static var player_count := 4      # 这一局几个人（2–4）：决定关卡用哪套变体（机关降/升规格）
static var frog_count := 4        # 场上蛙数：永远是一家四口，每关每只蛙都有高光
static var level_id := ""         # 正在玩的关（"" = 在选关界面）
