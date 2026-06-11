// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {
    PackedUserOperation
} from "@account-abstraction/interfaces/PackedUserOperation.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {IEntryPoint} from "@account-abstraction/interfaces/IEntryPoint.sol";
import {
    MessageHashUtils
} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {MinimalAccount} from "../../src/ethereum/MinimalAccount.sol";
contract SendPackedUserOp is Script {
    //使用MessageHashUtils库
    using MessageHashUtils for bytes32;
    //生成未签名的用户操作，返回签名打包后的用户操作
    function generateSignedUserOperation(
        bytes memory callData,
        HelperConfig.NetworkConfig memory config,
        address minimalAccount
    ) public returns (PackedUserOperation memory) {
        //获取nonce
        uint256 nonce = vm.getNonce(minimalAccount) - 1;
        //生成未签名的用户操作
        PackedUserOperation memory userOp = _generateSignedUserOperation(
            minimalAccount,
            nonce,
            callData
        );
        //获取用户操作hash
        bytes32 userOpHash = IEntryPoint(config.entryPoint).getUserOpHash(
            userOp
        );
        //获取签名消息hash
        bytes32 digest = userOpHash.toEthSignedMessageHash();
        uint256 ANVIL_DEFAULT_PRIVATE_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
        uint8 v;
        bytes32 r;
        bytes32 s;
        //如果chainId为31337，则使用anvil的私钥签名
        if (block.chainid == 31337) {
            (v, r, s) = vm.sign(ANVIL_DEFAULT_PRIVATE_KEY, digest);
        } else {
            (v, r, s) = vm.sign(config.privateKey, digest);
        }
        //签名
        userOp.signature = abi.encodePacked(r, s, v);
        //返回签名打包后的用户操作
        return userOp;
    }
    // 生成未签名的用户操作
    function _generateSignedUserOperation(
        address sender,
        uint256 nonce,
        bytes memory callData
    ) internal pure returns (PackedUserOperation memory) {
        uint128 verificationGasLimit = 16777216;
        uint128 callGasLimit = verificationGasLimit;
        uint128 maxPriorityFeePerGas = 256;
        uint128 maxFeePerGas = maxPriorityFeePerGas;
        return
            PackedUserOperation({
                sender: sender,
                nonce: nonce,
                initCode: hex"",
                callData: callData,
                accountGasLimits: bytes32(
                    (uint256(verificationGasLimit) << 128) |
                        uint256(callGasLimit)
                ),
                preVerificationGas: verificationGasLimit,
                gasFees: bytes32(
                    (uint256(maxPriorityFeePerGas) << 128) |
                        uint256(maxFeePerGas)
                ),
                paymasterAndData: hex"",
                signature: hex""
            });
    }
}
