class_name Layers
## 物理层位掩码（与 project.godot 的 layer_names 对应）

const WORLD := 1        # 层 1：静态地形、门
const FROGS := 2        # 层 2：青蛙
const PROPS := 4        # 层 3：可推/可吞的道具（滚球）
const PLATFORMS := 8    # 层 4：会动的平台（青蛙站上去会被带着走）
const TRIGGERS := 16    # 层 5：开关、蛋、陷阱等感应区

## 青蛙会撞到的东西
const FROG_MASK := WORLD | FROGS | PROPS | PLATFORMS
## 道具会撞到的东西
const PROP_MASK := WORLD | FROGS | PROPS | PLATFORMS
## 舌头射线能打到的东西
const TONGUE_MASK := WORLD | FROGS | PROPS | PLATFORMS
