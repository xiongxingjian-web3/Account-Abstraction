//SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;
import {Script} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {MinimalAccount} from "../../src/ethereum/MinimalAccount.sol";

contract DeployMinimal is Script {
    function run() public {
        deployMinimalAccount();
    }
    //部署最小账户，返回配置和最小账户
    function deployMinimalAccount()
        public
        returns (
            HelperConfig.NetworkConfig memory config,
            MinimalAccount minimalAccount
        )
    {
        HelperConfig helperConfig = new HelperConfig();
        config = helperConfig.getConfig();
        vm.startBroadcast(config.account);
        minimalAccount = new MinimalAccount(config.entryPoint);
        //权限分配
        minimalAccount.transferOwnership(config.account);
        vm.stopBroadcast();
        return (config, minimalAccount);
    }
}
