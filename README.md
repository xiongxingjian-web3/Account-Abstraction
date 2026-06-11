# Foundry Account Abstraction

基于 Foundry 的账户抽象（Account Abstraction）学习项目，同时覆盖 **Ethereum ERC-4337** 与 **zkSync Era Native AA** 两条技术路线。

## 项目结构

```
foundry-account-abstraction/
├── src/
│   ├── ethereum/MinimalAccount.sol   # EIP-4337 最小智能账户
│   └── zksync/ZkMinimalAccount.sol   # zkSync Native AA 最小账户
├── test/
│   ├── ethereum/MinimalAccountTest.t.sol
│   └── zksync/ZkMinimalAccountTest.t.sol
├── script/
│   └── ethereum/
│       ├── DeployMinimal.s.sol       # 部署 MinimalAccount
│       ├── HelperConfig.s.sol        # 多链配置
│       └── SendPackedUserOp.s.sol    # 构造并发送 UserOperation
├── lib/                              # Git submodules
└── foundry.toml                      # 双 profile 配置
```

## 核心合约

### MinimalAccount（Ethereum / ERC-4337）

- 实现 `IAccount` 接口，绑定 `EntryPoint`
- `validateUserOp`：验证 owner 对 UserOp 的 EIP-191 签名
- `execute`：仅 EntryPoint 或 owner 可调用，执行外部调用
- `_payPrefund`：向 EntryPoint 预付缺失的 Gas 费用

### ZkMinimalAccount（zkSync Era）

- 实现 zkSync `IAccount` 接口
- `validateTransaction`：验证交易签名、余额，并递增 nonce
- `executeTransaction`：Bootloader 或 owner 执行交易
- `payForTransaction`：仅 Bootloader 可向 Bootloader 支付 Gas 费

## 环境准备

### 依赖

- [Foundry](https://book.getfoundry.sh/getting-started/installation)
- zkSync 测试需 [foundry-zksync](https://github.com/matter-labs/foundry-zksync)

### 初始化

```bash
git clone <your-repo-url>
cd foundry-account-abstraction
git submodule update --init --recursive
cp .env.example .env
# 编辑 .env，填入私钥和 RPC（.env 不会被 git 跟踪）
```

## 开发与测试

### Ethereum（默认 profile）

```bash
forge build
forge test -vv
```

### zkSync

```bash
FOUNDRY_PROFILE=zksync forge build --zksync
FOUNDRY_PROFILE=zksync forge test --zksync --system-mode=true -vv
```

> `testZkValidateTransaction` 依赖 zkSync 系统合约，必须加 `--system-mode=true`。

## 部署

### 本地 Anvil

```bash
anvil
# 新终端
forge script script/ethereum/DeployMinimal.s.sol:DeployMinimal --rpc-url http://127.0.0.1:8545 --broadcast
```

### Arbitrum Sepolia 示例

```bash
forge script script/ethereum/DeployMinimal.s.sol:DeployMinimal \
  --rpc-url $ARBITRUM_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast
```

环境变量说明见 `.env.example`。`HelperConfig` 支持 `PRIVATE_KEY` 或 `ARBITRUM_PRIVATE_KEY`。

## 支持的链

| 链 | Chain ID | EntryPoint |
|----|----------|------------|
| Anvil (本地) | 31337 | 自动部署 |
| Ethereum Sepolia | 11155111 | `0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789` |
| Arbitrum Sepolia | 421614 | `0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789` |
| Arbitrum Mainnet | 42161 | `0x0000000071727De22E5E9d8BAf0edAc6f37da032` |

## 安全说明

- **切勿**将 `.env` 或含私钥的文件提交到 Git
- 本项目为学习/面试用途，**未经过审计**，请勿用于生产环境或存放真实资产
- 若私钥曾意外泄露，请立即废弃并轮换

## License

MIT
