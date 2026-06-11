// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {EntryPoint} from "@account-abstraction/core/EntryPoint.sol";

contract HelperConfig is Script {
    error HelperConfig_InvalidChainId();

    struct NetworkConfig {
        address entryPoint;
        address account;
        uint256 privateKey; // 新增：方便签名时使用
    }

    // 链 ID 常量
    uint256 constant ETH_SEPOLIA_CHAIN_ID = 11155111;
    uint256 constant ARB_SEPOLIA_CHAIN_ID = 421614;
    uint256 constant ARB_MAINNET_CHAIN_ID = 42161;
    uint256 constant ZKSYNC_SEPOLIA_CHAIN_ID = 300;
    uint256 constant LOCAL_CHAIN_ID = 31337;

    // 默认地址（仅作为占位，实际会从环境变量读取）
    address constant BURNER_WALLET = 0x41548c5E5571eD572BB0f411c9eb308298Aa9cE1;
    address constant ANVIL_DEFAULT_WALLET =
        0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    uint256 constant ANVIL_DEFAULT_PRIVATE_KEY =
        0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;

    mapping(uint256 chainId => NetworkConfig) public networkConfigs;
    NetworkConfig public localNetworkConfig;

    constructor() {
        // 注册各链配置
        networkConfigs[ETH_SEPOLIA_CHAIN_ID] = getEthSepoliaConfig();
        networkConfigs[ARB_SEPOLIA_CHAIN_ID] = getArbSepoliaConfig();
        networkConfigs[ARB_MAINNET_CHAIN_ID] = getArbMainnetConfig();
        networkConfigs[ZKSYNC_SEPOLIA_CHAIN_ID] = getZkSyncSepoliaConfig();
        // LOCAL_CHAIN_ID 由 getOrCreateAnvilEthConfig 动态生成，不在此注册
    }

    function getConfig() public returns (NetworkConfig memory) {
        return getConfigByChainId(block.chainid);
    }

    function getConfigByChainId(
        uint256 chainId
    ) public returns (NetworkConfig memory) {
        if (chainId == LOCAL_CHAIN_ID) {
            return getOrCreateAnvilEthConfig();
        } else if (networkConfigs[chainId].entryPoint != address(0)) {
            return networkConfigs[chainId];
        } else {
            revert HelperConfig_InvalidChainId();
        }
    }

    // -------------------- 各链配置 --------------------

    function getEthSepoliaConfig() public view returns (NetworkConfig memory) {
        return
            NetworkConfig({
                entryPoint: 0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789,
                account: _getDeployer(),
                privateKey: _getPrivateKey()
            });
    }

    function getArbSepoliaConfig() public view returns (NetworkConfig memory) {
        return
            NetworkConfig({
                entryPoint: 0x5FF137D4b0FDCD49DcA30c7CF57E578a026d2789,
                account: _getDeployer(),
                privateKey: _getPrivateKey()
            });
    }

    function getArbMainnetConfig() public view returns (NetworkConfig memory) {
        // Arbitrum Mainnet 官方 EntryPoint（注意此地址是 EIP-4337 官方部署的）
        return
            NetworkConfig({
                entryPoint: 0x0000000071727De22E5E9d8BAf0edAc6f37da032,
                account: _getDeployer(),
                privateKey: _getPrivateKey()
            });
    }

    function getZkSyncSepoliaConfig()
        public
        view
        returns (NetworkConfig memory)
    {
        // zkSync Sepolia 暂未正式部署 EntryPoint，此处用 address(0) 占位，实际需替换
        return
            NetworkConfig({
                entryPoint: address(0), // TODO: 填写正确的 EntryPoint
                account: _getDeployer(),
                privateKey: _getPrivateKey()
            });
    }

    function getOrCreateAnvilEthConfig() public returns (NetworkConfig memory) {
        if (localNetworkConfig.account != address(0)) {
            return localNetworkConfig;
        }
        // 本地部署一个新的 EntryPoint
        vm.startBroadcast(ANVIL_DEFAULT_WALLET);
        EntryPoint entryPoint = new EntryPoint();
        vm.stopBroadcast();
        localNetworkConfig = NetworkConfig({
            entryPoint: address(entryPoint),
            account: ANVIL_DEFAULT_WALLET,
            privateKey: ANVIL_DEFAULT_PRIVATE_KEY
        });
        return localNetworkConfig;
    }

    // -------------------- 辅助函数 --------------------

    function _getDeployer() internal view returns (address) {
        // 优先使用环境变量 DEPLOYER_ADDRESS，否则使用默认 burner
        address deployer = vm.envOr("DEPLOYER_ADDRESS", BURNER_WALLET);
        require(
            deployer != address(0),
            "HelperConfig: deployer address is zero"
        );
        return deployer;
    }

    function _getPrivateKey() internal view returns (uint256) {
        if (vm.envExists("PRIVATE_KEY")) {
            return vm.envUint("PRIVATE_KEY");
        }
        return vm.envUint("ARBITRUM_PRIVATE_KEY");
    }
}
