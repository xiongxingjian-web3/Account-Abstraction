// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test, console2} from "forge-std/Test.sol";
import {MinimalAccount} from "../../src/ethereum/MinimalAccount.sol";
import {HelperConfig} from "../../script/ethereum/HelperConfig.s.sol";
import {DeployMinimal} from "../../script/ethereum/DeployMinimal.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {SendPackedUserOp} from "../../script/ethereum/SendPackedUserOp.s.sol";
import {
    PackedUserOperation
} from "@account-abstraction/interfaces/PackedUserOperation.sol";
import {IEntryPoint} from "@account-abstraction/interfaces/IEntryPoint.sol";
import {
    MessageHashUtils
} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
contract MinimalAccountTest is Test {
    using MessageHashUtils for bytes32;
    SendPackedUserOp public sendPackedUserOp;
    DeployMinimal public deployMinimal;
    ERC20Mock public usdc;
    HelperConfig.NetworkConfig public config;
    MinimalAccount public minimalAccount;
    uint256 public constant AMOUNT = 1e18;
    address public randomUser = makeAddr("randomUser");
    function setUp() public {
        deployMinimal = new DeployMinimal();
        sendPackedUserOp = new SendPackedUserOp();
        (config, minimalAccount) = deployMinimal.deployMinimalAccount();
        usdc = new ERC20Mock();
    }
    //测试所有者可以执行命令
    function testOwnerCanExecuteCommands() public {
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        //获取usdc合约地址
        address dest = address(usdc);
        //设置金额
        uint256 value = 0;
        //生成函数数据
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );
        //执行命令
        vm.prank(minimalAccount.owner());
        minimalAccount.execute(dest, value, functionData);
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }
    //测试非所有者不能执行命令
    function testNonOwnerCannotExecuteCommands() public {
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );
        vm.prank(randomUser);
        vm.expectRevert(
            MinimalAccount.MinimalAccount_NotFromEntryPointOrOwner.selector
        );
        minimalAccount.execute(dest, value, functionData);
    }
    //测试恢复签名地址操作
    function testRecoverSignedOp() public {
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );
        //生成执行函数数据
        bytes memory executeCallData = abi.encodeWithSelector(
            minimalAccount.execute.selector,
            dest,
            value,
            functionData
        );
        //生成签名打包后的用户操作，因为没有实际操作executeCallData可以写成hex""(hex"", config)
        PackedUserOperation memory packedUserOp = sendPackedUserOp
            .generateSignedUserOperation(
                executeCallData,
                config,
                address(minimalAccount)
            );
        //获取用户操作hash
        bytes32 userOperationHash = IEntryPoint(config.entryPoint)
            .getUserOpHash(packedUserOp);
        //恢复签名地址
        address actualSigner = ECDSA.recover(
            userOperationHash.toEthSignedMessageHash(),
            packedUserOp.signature
        );
        //断言签名是否正确
        assertEq(actualSigner, minimalAccount.owner());
    }

    // function testRecoverSignedOp() public {
    //     PackedUserOperation memory packedUserOp = sendPackedUserOp
    //         .generateSignedUserOperation(hex"", config);

    //     bytes32 userOperationHash = IEntryPoint(config.entryPoint)
    //         .getUserOpHash(packedUserOp);

    //     address actualSigner = ECDSA.recover(
    //         userOperationHash.toEthSignedMessageHash(),
    //         packedUserOp.signature
    //     );
    //     assertEq(actualSigner, minimalAccount.owner());
    // }

    //测试用户操作验证
    function testValidationOfUserOps() public {
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );
        //生成执行函数数据
        bytes memory executeCallData = abi.encodeWithSelector(
            minimalAccount.execute.selector,
            dest,
            value,
            functionData
        );
        //生成签名打包后的用户操作
        PackedUserOperation memory packedUserOp = sendPackedUserOp
            .generateSignedUserOperation(
                executeCallData,
                config,
                address(minimalAccount)
            );
        //获取用户操作hash
        bytes32 userOperationHash = IEntryPoint(config.entryPoint)
            .getUserOpHash(packedUserOp);
        vm.prank(config.entryPoint);
        //验证用户操作
        uint256 validationData = minimalAccount.validateUserOp(
            packedUserOp,
            userOperationHash,
            AMOUNT
        );
        //断言验证数据是否正确
        assertEq(validationData, 0);
    }
    function testEntryPointCanExecuteCommands() public {
        assertEq(usdc.balanceOf(address(minimalAccount)), 0);
        address dest = address(usdc);
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(
            ERC20Mock.mint.selector,
            address(minimalAccount),
            AMOUNT
        );
        //生成执行函数数据
        bytes memory executeCallData = abi.encodeWithSelector(
            minimalAccount.execute.selector,
            dest,
            value,
            functionData
        );
        //生成签名打包后的用户操作
        PackedUserOperation memory packedUserOp = sendPackedUserOp
            .generateSignedUserOperation(
                executeCallData,
                config,
                address(minimalAccount)
            );
        PackedUserOperation[] memory Ops = new PackedUserOperation[](1);
        Ops[0] = packedUserOp;
        vm.deal(address(minimalAccount), AMOUNT);
        vm.prank(randomUser, randomUser);
        //handleOps自动执行 executeCallData是packedUserOp.callData
        IEntryPoint(config.entryPoint).handleOps(Ops, payable(randomUser));
        assertEq(usdc.balanceOf(address(minimalAccount)), AMOUNT);
    }
}
