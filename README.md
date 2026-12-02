# TableRoundAudit｜统计报表舍入一致性核验

TableRoundAudit 检查一张统计表中的分项、行合计、列合计和可选总计，判断这些显示值能否由同一组原始数值独立四舍五入得到。项目提供纯 MoonBit 核验库及读取 CSV 的 Node.js 命令行。

## 运行演示

CI 使用 MoonBit 编译器 0.10.14+7d59c7ec9 和 Node.js 22。命令行需要 Node.js 22 或更新版本。在项目根目录执行以下命令。

```sh
moon run --target js cmd/audit -- examples/feasible.csv --raw-scale 2 --display-scale 1
moon run --target js cmd/audit -- examples/conflict.csv --raw-scale 2 --display-scale 1
```

第一张表返回 `feasible`，并给出按输入行列顺序排列的原始值示例。第二张表返回 `conflict`，并给出冲突约束。以样例为例，North 行总和至少为 2.05，South 行的 B 类至少为 0.95，两者合计至少为 3.00。同一组值也等于 North 行的 A 类加上 B 类列总和，分别至多为 1.04 和 1.94，合计至多为 2.98。两组约束相差 0.02，因此无法同时成立。

| 退出码 | JSON 状态 | 含义 |
| --- | --- | --- |
| 0 | `feasible` | 存在可行的原始值组合，见 `witness` |
| 1 | `conflict` | 约束相互冲突，见 `cut` |
| 2 | `invalid_input` | 文件、格式、精度或数值无效，见 `message` |

也可用带总计的中文预算表演示标准输入。参数 `-` 表示从管道读取 CSV。

```sh
cat examples/zh-budget.csv | moon run --target js cmd/audit -- - --raw-scale 2 --display-scale 1
```

报告中的原始值和数值缺口采用十进制字符串，便于精确传输。冲突报告的 `rows`、`columns` 标出冲突证明所用的行列集合，`includes_source`、`includes_sink` 标出该集合是否包含行合计的起点和列合计的终点。跨入集合的数值下界之和为 `required_inflow`，跨出集合的数值上界之和为 `available_outflow`。正的 `gap` 表示该集合无法满足流量守恒。单凭这些约束可以发现冲突，具体哪个原始记录需要更正由发布者复核。

## CSV 输入

- UTF-8 CSV 支持引号、引号转义、带引号的跨行标签和空行。第一行为列标签，第一列为行标签，最后一行和最后一列分别使用 `Total`（大小写均可）或 `合计`。右下角可填写总计，空字段表示省略总计。
- 单张表支持 1 到 64 个数据行及 1 到 64 个数据列，CLI 接收至多 1 MiB 的输入文件。数值使用非负十进制小数，原始精度与显示精度范围为 `0 <= display_scale <= raw_scale <= 9`。数值换算到原始精度后，显示值最多为 10,000,000,000,000 个整数单位。
- `--raw-scale` 是原始数值可用的小数位数，`--display-scale` 是表格展示的小数位数。每个分项和每个合计使用同一规则独立舍入，正中间时向上取整。

## MoonBit 库

`parse_csv` 把 CSV 内容转换为 `Table`。也可直接构造 `Table`，调用 `audit(table, raw_scale=2, display_scale=1)`。库返回 `Feasible` 或 `Conflict`，输入无效时抛出 `AuditError`。可行解使用原始精度下的整数单位，例如原始精度为 2 时，`104` 表示 `1.04`。

求解器把每个显示值转换为整数闭区间，并将分项、行合计、列合计和可选总计编码为带上下界的网络流。小表测试用独立穷举校验了 209 种合计组合。[算法与冲突证明](docs/algorithm.md)

```sh
moon fmt --check
moon check --target all --deny-warn
moon build --target js --deny-warn
moon test --target js --deny-warn
moon test --target wasm-gc --deny-warn
```

项目许可证为 MIT。求解器独立实现，随仓库提供的 CSV 均为自编数据。
